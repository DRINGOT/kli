`kubectl logs <pod> --previous` shows the error of the last run.
---
`Read-only file system` on `/buffer`. `kubectl describe pod <pod>`, under
`Mounts`, shows `(ro)`.
---
Remove `readOnly: true` from the volume mount (`kubectl edit`, or a JSON
patch on `/spec/template/spec/containers/0/volumeMounts/0/readOnly`).
