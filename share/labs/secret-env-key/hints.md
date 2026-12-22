The container cannot be created: `kubectl describe pod <pod>`, events.
---
The kubelet cannot find a key in the Secret. List its keys without
printing the values: `kubectl describe secret db-credentials`.
---
Reference the key that exists: a JSON patch on
`/spec/template/spec/containers/0/env/0/valueFrom/secretKeyRef/key`.
