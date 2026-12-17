# CivicTrack Helm chart

This chart packages the existing CivicTrack Deployment and NodePort Service. It keeps the local image, port `30080`, health probes, and demo mode unchanged.

From the project root, validate and deploy it to the existing Docker Desktop cluster:

```powershell
helm lint .\helm\civictrack
helm upgrade --install civictrack .\helm\civictrack --namespace default --take-ownership
```

`--take-ownership` lets Helm manage the existing `civictrack` Deployment and `civictrack-service` without replacing their names. Use Helm for future updates to these resources instead of applying the same Deployment and Service separately with `kubectl`.

The existing PVC is not included because the application Deployment does not currently mount it.
