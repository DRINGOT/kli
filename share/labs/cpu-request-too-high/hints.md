A Pending pod has not been scheduled. `kubectl describe pod <pod>` shows a
FailedScheduling event.
---
`Insufficient cpu`. Compare the request with what a node can offer:
`kubectl describe node | grep -A6 Allocatable`.
---
Lower the CPU request and limit: `kubectl set resources
deployment/encoder --requests=cpu=<value> --limits=cpu=<value>`.
