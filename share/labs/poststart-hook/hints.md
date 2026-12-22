`kubectl describe pod <pod>`: look for `FailedPostStartHook` in the
events.
---
The hook runs a path that does not exist. Where is the ConfigMap mounted?
See `Mounts` in the same output.
---
Fix the hook command: JSON patch on
`/spec/template/spec/containers/0/lifecycle/postStart/exec/command`.
