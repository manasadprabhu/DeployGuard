[CmdletBinding()]
param(
    [string]$BaseUrl = "http://localhost:30080",
    [string]$KubectlExecutable = "kubectl",
    [int]$TimeoutSeconds = 120
)

$ErrorActionPreference = "Stop"

function Get-ActiveCivicTrackPods {
    $result = & $KubectlExecutable get pods -l app=civictrack -o json
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read CivicTrack pods."
    }
    $pods = ($result | ConvertFrom-Json).items
    return @($pods | Where-Object { $null -eq $_.metadata.deletionTimestamp })
}

function Wait-ForSingleReadyPod {
    $deadline = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $deadline) {
        $pods = @(Get-ActiveCivicTrackPods)
        if ($pods.Count -eq 1 -and
            $pods[0].status.phase -eq "Running" -and
            $pods[0].status.containerStatuses[0].ready -eq $true) {
            return $pods[0]
        }
        Write-Host "Waiting for one ready CivicTrack pod..."
        Start-Sleep -Seconds 2
    }
    throw "CivicTrack did not have exactly one ready pod within 60 seconds."
}

Write-Host "Checking that CivicTrack is healthy before the test..."
$health = Invoke-RestMethod -Uri "$BaseUrl/health" -TimeoutSec 5
if ($health.status -ne "healthy") {
    throw "CivicTrack is not healthy; recovery test cannot start."
}

$pod = Wait-ForSingleReadyPod
$podName = $pod.metadata.name
$restartsBefore = [int]$pod.status.containerStatuses[0].restartCount
$startedAt = Get-Date
Write-Host "Pod: $podName"
Write-Host "Restarts before failure: $restartsBefore"
Write-Host "Triggering the controlled application failure..."

try {
    Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$BaseUrl/demo/failure" -TimeoutSec 5 | Out-Null
    throw "The failure endpoint returned unexpectedly without an outage response."
}
catch [System.Net.WebException] {
    $response = $_.Exception.Response
    if ($null -eq $response -or [int]$response.StatusCode -ne 503) {
        throw
    }
    Write-Host "Failure confirmed: CivicTrack returned HTTP 503."
}

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
$recoveryDetected = $false
$podWasReplaced = $false
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    $pods = @(Get-ActiveCivicTrackPods)
    $originalPod = $pods | Where-Object { $_.metadata.name -eq $podName } | Select-Object -First 1

    if ($null -ne $originalPod) {
        $restartsNow = [int]$originalPod.status.containerStatuses[0].restartCount
        if ($restartsNow -gt $restartsBefore) {
            $recoveryDetected = $true
            Write-Host "Kubernetes restarted the container. Restart count: $restartsNow"
            break
        }
    }
    elseif ($pods.Count -gt 0) {
        # Kubernetes can also recover by replacing a failed pod during a rollout.
        $recoveryDetected = $true
        $podWasReplaced = $true
        Write-Host "Kubernetes replaced the failed pod with $($pods[0].metadata.name)."
        break
    }
}

if (-not $recoveryDetected) {
    throw "Kubernetes did not restart or replace the application within $TimeoutSeconds seconds."
}

while ((Get-Date) -lt $deadline) {
    try {
        $health = Invoke-RestMethod -Uri "$BaseUrl/health" -TimeoutSec 5
        if ($health.status -eq "healthy") {
            $elapsed = [math]::Round(((Get-Date) - $startedAt).TotalSeconds, 1)
            Write-Host "PASS: CivicTrack recovered and is accessible after $elapsed seconds."
            if ($podWasReplaced) {
                Write-Host "Recovery mechanism: pod replacement"
            }
            else {
                $restartsAfter = & $KubectlExecutable get pod $podName `
                    -o jsonpath='{.status.containerStatuses[0].restartCount}'
                Write-Host "Restarts before: $restartsBefore; restarts after: $restartsAfter"
            }
            exit 0
        }
    }
    catch {
        Write-Host "Waiting for CivicTrack to become accessible..."
    }
    Start-Sleep -Seconds 2
}

throw "Kubernetes recovered the application, but CivicTrack did not become accessible within $TimeoutSeconds seconds."
