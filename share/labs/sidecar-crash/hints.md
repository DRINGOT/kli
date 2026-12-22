A pod has several containers: `kubectl get pod <pod> -o
jsonpath='{.spec.containers[*].name}'`. `kubectl logs` shows the first one
unless you pass `-c`.
---
`kubectl logs <pod> -c log-shipper --previous`: the sidecar needs a
variable.
---
`kubectl set env deployment/shop -c log-shipper SHIP_TO=http://logs.internal:9000`.
