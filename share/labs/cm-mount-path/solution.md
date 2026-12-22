# Solution

The logs and the mounts disagree:

    kubectl -n lab-cm-mount-path logs deployment/proxy --previous   # FATAL: config file /etc/proxy/proxy.conf not found
    kubectl -n lab-cm-mount-path describe pod -l app=proxy          # Mounts: /config from config (ro)

Mount the ConfigMap in the directory the app reads:

```bash
kubectl -n lab-cm-mount-path patch deployment proxy --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/volumeMounts/0/mountPath","value":"/etc/proxy"}]'
```
