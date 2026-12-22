A pod stuck in ContainerCreating usually waits for a volume. The events
say which one: `kubectl describe pod <pod>`, look for FailedMount.
---
`secret "gateway-tls" not found`. List what exists: `kubectl get secrets`.
---
Create it with the two keys the app reads, then restart the rollout so you
do not wait for the kubelet to retry: `kubectl create secret generic
gateway-tls --from-literal=tls.crt=... --from-literal=tls.key=...`.
