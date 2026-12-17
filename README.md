# DeployGuard

DeployGuard automates the build, containerization, deployment, and recovery of the **CivicTrack** sample Flask application. Jenkins builds and tests the Docker image, Docker Desktop supplies the local image and Kubernetes cluster, and Kubernetes health checks restart the application container after a failure.

CivicTrack is the demonstration website; DeployGuard is the deployment and self-healing system around it. No separate DeployGuard website, AI service, cloud infrastructure, Prometheus, or Grafana is required.

## Project structure

```text
application/                 CivicTrack Flask application and unit tests
  static/deployguard-demo.js Browser recovery-status control
  templates/index.html      CivicTrack page with the DeployGuard demo section
  Dockerfile                Container image definition
automation/
  deploy.ps1                Build, test, deploy, and health verification
  test-recovery.ps1         Automated failure and recovery demonstration
kubernetes/
  deployment.yaml           Deployment, probes, and persistent data mount
  service.yaml              NodePort service on port 30080
  pvc.yaml                  Complaint-database storage
Jenkinsfile                 Jenkins build, test, deployment, and verification pipeline
```

## Prerequisites

- Windows with Docker Desktop running and its Kubernetes cluster enabled
- Jenkins running on the same Windows computer
- Git
- PowerShell

The supplied configuration uses the `docker-desktop` Kubernetes context and the `default` namespace. The website is exposed at **http://localhost:30080**.

## Deploy from PowerShell

Run these commands from the project root:

```powershell
# Optional: make kubectl use Docker Desktop explicitly.
kubectl config use-context docker-desktop

# Build the image, run unit tests in the container, deploy, and verify health.
powershell -ExecutionPolicy Bypass -File .\automation\deploy.ps1
```

The default `latest` tag forces a rollout so that a rebuilt local image is used. Jenkins uses its unique build number as the image tag instead.

To check the deployment manually:

```powershell
kubectl get deployment civictrack
kubectl get pods -l app=civictrack
Invoke-RestMethod http://localhost:30080/health
```

The expected health response is `{"status":"healthy"}`. Complaints are stored in `/data/civictrack.db` on the `civictrack-pvc` persistent volume, so container restarts do not remove them.

## Jenkins setup and Kubernetes access fix

The pipeline uses a Jenkins **Secret file** credential instead of depending on the Jenkins service account's home directory. This avoids the common problem where Jenkins runs as `LocalSystem` but the kubeconfig belongs to `C:\Users\sujan`.

1. Start Docker Desktop and wait until `kubectl get nodes` shows `docker-desktop` as `Ready`.
2. Open Jenkins at `http://localhost:8080`.
3. Open **Manage Jenkins → Credentials → System → Global credentials → Add Credentials**.
4. Select **Secret file**, upload `C:\Users\sujan\.kube\config`, set **ID** to `deployguard-kubeconfig`, and save. Do not commit this file to Git.
5. Open the **DeployGuard-Pipeline** job and select **Configure**.
6. Under **Pipeline**, select **Pipeline script from SCM**, choose **Git**, and enter the repository URL `https://github.com/manasadprabhu/DeployGuard`.
7. Set the branch specifier to the repository branch containing this Jenkinsfile (normally `*/main`) and set **Script Path** to `Jenkinsfile`.
8. Save and select **Build Now**.

The pipeline performs the following stages:

1. Build `civictrack-app:<BUILD_NUMBER>` and update the local `latest` tag.
2. Run the Flask unit tests inside the image.
3. Apply the PVC, Service, and Deployment using the uploaded kubeconfig.
4. Wait for the rollout and verify `http://localhost:30080/health`.

The Docker Desktop executable paths in `Jenkinsfile` match this computer. Change the two `environment` values if Docker Desktop is installed elsewhere. The Credentials Binding and Pipeline plugins must be installed; they are already used by this Jenkins configuration.

## Demonstrate automatic recovery

### Option 1: Website control

1. Open **http://localhost:30080**.
2. In **DeployGuard Recovery Demo**, confirm that CivicTrack is online.
3. Click **Simulate Application Failure**. The demo-only endpoint makes the running process return HTTP 503 for every request, including `/health`.
4. The readiness probe removes the pod from Service endpoints. After two failed liveness checks, Kubernetes restarts the container.
5. The new process starts with a clear demo-failure state, the health checks pass, and the panel reports that recovery is complete. Keep the page open while it polls for recovery.

### Option 2: Automated PowerShell evidence

```powershell
powershell -ExecutionPolicy Bypass -File .\automation\test-recovery.ps1
```

The script records the pod's restart count, triggers the outage, waits for the count to increase, and verifies that the website is healthy again. A successful run ends with:

```text
PASS: CivicTrack recovered and is accessible after ... seconds.
```

Useful supporting evidence during a faculty demonstration:

```powershell
kubectl get pods -l app=civictrack
kubectl describe pod -l app=civictrack
kubectl get events --sort-by=.lastTimestamp
```

Look for `Liveness probe failed`, `Killing`, `Created`, and `Started`, followed by a `1/1 Running` pod and an incremented `RESTARTS` value.

## Scope and safety

The failure endpoint is intentionally enabled only for this local demonstration through `DEPLOYGUARD_DEMO_ENABLED=true`. It is not an external monitoring feature. For a normal non-demo deployment, set that value to `false`; the recovery panel and failure endpoint will then be disabled while the health checks continue to work.

This project targets a local, single-node Docker Desktop cluster. Locally built images are available directly to that cluster, so no container registry or cloud deployment is needed.
