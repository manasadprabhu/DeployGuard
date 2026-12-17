pipeline {
    agent any

    options {
        disableConcurrentBuilds()
    }

    environment {
        DOCKER_EXECUTABLE = 'C:\\Users\\sujan\\AppData\\Local\\Programs\\DockerDesktop\\resources\\bin\\docker.exe'
        KUBECTL_EXECUTABLE = 'C:\\Users\\sujan\\AppData\\Local\\Programs\\DockerDesktop\\resources\\bin\\kubectl.exe'
    }

    stages {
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

        stage('Deploy and Verify') {
            steps {
                withCredentials([file(credentialsId: 'deployguard-kubeconfig', variable: 'KUBECONFIG')]) {
                    bat 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File automation/deploy.ps1 -ImageTag %BUILD_NUMBER% -SkipBuild -SkipTests -DockerExecutable "%DOCKER_EXECUTABLE%" -KubectlExecutable "%KUBECTL_EXECUTABLE%"'
                }
            }
        }
    }
}
