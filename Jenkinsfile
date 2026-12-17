
pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
    }

    environment {
        DOCKER_EXECUTABLE = 'C:\\Users\\sujan\\AppData\\Local\\Programs\\DockerDesktop\\resources\\bin\\docker.exe'
        KUBECTL_EXECUTABLE = 'C:\\Users\\sujan\\AppData\\Local\\Programs\\DockerDesktop\\resources\\bin\\kubectl.exe'
        HELM_EXECUTABLE = 'C:\\Users\\sujan\\AppData\\Local\\Microsoft\\WinGet\\Packages\\Helm.Helm_Microsoft.Winget.Source_8wekyb3d8bbwe\\windows-amd64\\helm.exe'
    }

    stages {

        stage('Checkout SCM') {
            steps {
                checkout scm
            }
        }

        stage('Build Docker Image') {
            steps {
                bat '"%DOCKER_EXECUTABLE%" build -t civictrack-app:%BUILD_NUMBER% -t civictrack-app:latest application'
            }
        }

        stage('Test Application') {
            steps {
                bat '"%DOCKER_EXECUTABLE%" run --rm civictrack-app:%BUILD_NUMBER% python -m unittest discover -s tests -v'
            }
        }

        stage('Deploy Application - Helm') {
            steps {
                withCredentials([file(credentialsId: 'deployguard-kubeconfig', variable: 'KUBECONFIG')]) {
                    bat '"%HELM_EXECUTABLE%" upgrade --install civictrack helm/civictrack --namespace default --set image.tag=%BUILD_NUMBER% --force-conflicts --wait --timeout 180s'
                }
            }
        }

        stage('Verify Deployment - Kubernetes') {
            steps {
                withCredentials([file(credentialsId: 'deployguard-kubeconfig', variable: 'KUBECONFIG')]) {
                    bat '"%KUBECTL_EXECUTABLE%" rollout status deployment/civictrack -n default --timeout=180s'
                    bat '"%KUBECTL_EXECUTABLE%" get pods -n default'
                    bat '"%KUBECTL_EXECUTABLE%" get services -n default'

                    bat 'powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$r = Invoke-RestMethod -Uri http://localhost:30080/health -TimeoutSec 10; if ($r.status -ne \'healthy\') { throw \'CivicTrack health check failed\' }; Write-Host \'CivicTrack is healthy\'"'
                }
            }
        }

        stage('Post Actions') {
            steps {
                echo 'DeployGuard pipeline execution completed.'
            }
        }
    }

    post {
        success {
            echo 'DeployGuard: Build and deployment successful!'
        }
        failure {
            echo 'DeployGuard: Pipeline failed. Check the console output.'
        }
    }
}
