# Solution

The mount fails on a name that does not exist:

    kubectl -n lab-cm-volume-name describe pod -l app=edge   # configmap "nginx-config" not found
    kubectl -n lab-cm-volume-name get configmaps             # nginx-conf

```bash
kubectl -n lab-cm-volume-name patch deployment edge --type=json -p '[{"op":"replace","path":"/spec/template/spec/volumes/0/configMap/name","value":"nginx-conf"}]'
```
