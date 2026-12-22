The container exits by itself. Read what it printed last:
`kubectl logs <pod> --previous`.
---
`sh: slep: not found`, exit code 127: the shell could not find a command.
Read the command of the container: `kubectl get deployment poller -o yaml`.
---
Fix the word in the command, with `kubectl edit deployment poller` or a
JSON patch on `/spec/template/spec/containers/0/command`.
