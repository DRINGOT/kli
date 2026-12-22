`kubectl describe pdb web`: compare `Current` (healthy pods) with
`Desired`. A pod counts as healthy only when it is Ready.
---
`kubectl get pods`: the web pods are Running, 0/1 READY. Why is their
readiness probe failing? `kubectl describe pod <pod>`.
---
The probe tests `/tmp/healthy`, the app writes `/tmp/ready`. Fix the probe
in the Deployment.
