The spec asks for version 2: `kubectl get deployment api -o yaml`. Look
at the other fields of the spec, and at the conditions in the status.
---
`kubectl describe deployment api` shows `Progressing ... DeploymentPaused`:
the controller does not roll out a paused Deployment.
---
Resume it: `kubectl rollout resume deployment/api`.
