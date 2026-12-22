# Solution

The subPath names a key that the ConfigMap does not have, so the kubelet
mounts an empty directory instead of a file:

    kubectl -n lab-subpath-missing-key logs deployment/gateway --previous   # FATAL: /etc/gateway/gateway.conf is not a file
    kubectl -n lab-subpath-missing-key get configmap gateway-config -o jsonpath='{.data}'   # {"gateway.yaml": ...}

```bash
kubectl -n lab-subpath-missing-key patch deployment gateway --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/volumeMounts/0/subPath","value":"gateway.yaml"}]'
```
