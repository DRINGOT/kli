`kubectl describe pod <pod>`: read the FailedScheduling event.
---
`Insufficient memory`. Compare with `kubectl describe node | grep -A6
Allocatable`.
---
`kubectl set resources deployment/analytics --requests=memory=64Mi
--limits=memory=128Mi`.
