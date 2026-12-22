# Solution

The pod is Ready, but must stay Ready for an hour before it counts:

    kubectl -n lab-min-ready-seconds get deployment api                                     # READY 1/1, AVAILABLE 0
    kubectl -n lab-min-ready-seconds get deployment api -o jsonpath='{.spec.minReadySeconds}'   # 3600

```bash
kubectl -n lab-min-ready-seconds patch deployment api -p '{"spec":{"minReadySeconds":5}}'
kubectl -n lab-min-ready-seconds rollout status deployment/api --timeout=60s
```
