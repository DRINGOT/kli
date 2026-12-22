# Solution

The ConfigMap is updated, the subPath copy is not:

    kubectl -n lab-cm-subpath-no-update get configmap banner-config -o jsonpath='{.data.feature}'   # enabled
    kubectl -n lab-cm-subpath-no-update exec deploy/banner -- cat /etc/banner/feature              # disabled

```bash
kubectl -n lab-cm-subpath-no-update rollout restart deployment/banner
kubectl -n lab-cm-subpath-no-update rollout status deployment/banner --timeout=60s
```
