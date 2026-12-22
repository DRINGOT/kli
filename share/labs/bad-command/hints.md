The container never ran, so there are no logs. The runtime error is in
`kubectl describe pod <pod>`, under `Last State` and in the events.
---
`exec: "/bin/bash": stat /bin/bash: no such file or directory`. Minimal
images often have no bash. Which shell does busybox provide?
---
Replace the first element of `command` with `sh`, with `kubectl edit` or a
JSON patch on `/spec/template/spec/containers/0/command/0`.
