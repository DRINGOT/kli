# Solution

The container state gives the cause:

    kubectl -n lab-bad-command describe pod -l app=worker
    Last State: Terminated, Reason: StartError
    exec: "/bin/bash": stat /bin/bash: no such file or directory

busybox has `sh`, not `bash`. Change only the interpreter:

```bash
kubectl -n lab-bad-command patch deployment worker --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/command/0","value":"sh"}]'
```
