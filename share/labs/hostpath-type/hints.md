`kubectl describe pod <pod>`: look for FailedMount.
---
`hostPath type check failed: ... is not a directory`. With `type:
Directory`, the path must already exist on the node.
---
Use `type: DirectoryOrCreate` (JSON patch on
`/spec/template/spec/volumes/0/hostPath/type`).
