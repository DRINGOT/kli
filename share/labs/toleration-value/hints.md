`kubectl describe pod <pod>`: FailedScheduling mentions an untolerated
taint, although a toleration exists.
---
A toleration with `operator: Equal` must match key, value and effect
exactly, case included. Compare `kubectl describe nodes | grep Taints`
with the toleration in the Deployment.
---
JSON patch on `/spec/template/spec/tolerations/0/value` with `batch`.
