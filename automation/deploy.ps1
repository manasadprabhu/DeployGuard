[CmdletBinding()]
param(
    [string]$ImageName = "civictrack-app",
    [string]$ImageTag = "latest",
    [string]$BaseUrl = "http://localhost:30080",
    [string]$DockerExecutable = "docker",
    [string]$KubectlExecutable = "kubectl",
    [switch]$SkipBuild,
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Image = "${ImageName}:${ImageTag}"

function Invoke-NativeCommand {
    param(
        [string]$FilePath,
        [string[]]$Arguments
    )

    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$FilePath failed with exit code $LASTEXITCODE."
    }
}

if (-not $SkipBuild) {
    Write-Host "Building $Image..."
    Invoke-NativeCommand $DockerExecutable @(
        "build", "-t", $Image, "-t", "${ImageName}:latest",
        (Join-Path $ProjectRoot "application")
    )
}

if (-not $SkipTests) {
    Write-Host "Running application tests..."
    Invoke-NativeCommand $DockerExecutable @(
        "run", "--rm", $Image,
        "python", "-m", "unittest", "discover", "-s", "tests", "-v"
    )
}

Write-Host "Deploying $Image to Kubernetes..."
Invoke-NativeCommand $KubectlExecutable @("apply", "-f", (Join-Path $ProjectRoot "kubernetes/pvc.yaml"))
Invoke-NativeCommand $KubectlExecutable @("apply", "-f", (Join-Path $ProjectRoot "kubernetes/service.yaml"))

$deploymentPath = Join-Path $ProjectRoot "kubernetes/deployment.yaml"
$deploymentManifest = Get-Content -Raw $deploymentPath
$imagePlaceholder = "image: civictrack-app:latest"
if (-not $deploymentManifest.Contains($imagePlaceholder)) {
    throw "Could not find the CivicTrack image placeholder in $deploymentPath."
}

$deploymentManifest.Replace($imagePlaceholder, "image: $Image") |
    & $KubectlExecutable apply -f -
if ($LASTEXITCODE -ne 0) {
    throw "Could not apply the CivicTrack deployment."
}

# Reusing the latest tag does not change the pod template, so force a rollout.
if ($ImageTag -eq "latest") {
    Invoke-NativeCommand $KubectlExecutable @("rollout", "restart", "deployment/civictrack")
}

Invoke-NativeCommand $KubectlExecutable @(
    "rollout", "status", "deployment/civictrack", "--timeout=180s"
)

Write-Host "Verifying CivicTrack at $BaseUrl..."
for ($attempt = 1; $attempt -le 30; $attempt++) {
    try {
        $health = Invoke-RestMethod -Uri "$BaseUrl/health" -TimeoutSec 5
        if ($health.status -eq "healthy") {
            Write-Host "Deployment successful. CivicTrack is healthy at $BaseUrl."
            exit 0
        }
    }
    catch {
        Write-Host "Health check attempt $attempt of 30 failed; retrying..."
    }
    Start-Sleep -Seconds 2
}

throw "CivicTrack did not become healthy within 60 seconds."
