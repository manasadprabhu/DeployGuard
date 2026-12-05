pipeline {
    agent any

    stages {
        stage('Checkout') {
            steps {
                echo 'Fetching DeployGuard source code'
                checkout scm
            }
        }

        stage('Build') {
            steps {
                echo 'DeployGuard code fetched successfully!'
            }
        }
    }
}