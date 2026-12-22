# Solution

The logs and the mount agree:

    kubectl -n lab-volume-readonly logs deployment/collector --previous   # Read-only file system
    kubectl -n lab-volume-readonly describe pod -l app=collector          # /buffer from buffer (ro)

Mount the volume read-write:

```bash
kubectl -n lab-volume-readonly patch deployment collector --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/volumeMounts/0/readOnly","value":false}]'
```
