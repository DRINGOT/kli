The logs of an init container need `-c`: `kubectl logs <pod> -c migrate`
(names in `kubectl get pod <pod> -o jsonpath='{.spec.initContainers[*].name}'`).
---
The init container needs a variable that is not set.
---
`kubectl set env deployment/app -c migrate SCHEMA_VERSION=12`.
