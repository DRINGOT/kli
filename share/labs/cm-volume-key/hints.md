Stuck in ContainerCreating: `kubectl describe pod <pod>`, FailedMount.
---
`configmap references non-existent config key: app.yaml`. Compare with
the keys of `kubectl get configmap render-config -o yaml`.
---
Fix the `key` of the item, keep its `path`: JSON patch on
`/spec/template/spec/volumes/0/configMap/items/0/key`.
