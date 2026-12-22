Read the logs (`kubectl logs <pod> --previous`), then the `envFrom`
section of `kubectl get deployment cache-api -o yaml`.
---
`prefix: CFG_` is prepended to every key: the app gets `CFG_REDIS_HOST`.
---
Remove the prefix: JSON patch `remove` on
`/spec/template/spec/containers/0/envFrom/0/prefix`.
