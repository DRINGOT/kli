# Solution

The ConfigMap is right, the running pods still see the old value:

    kubectl -n lab-stale-config-env get configmap checkout-config -o jsonpath='{.data.PAYMENT_MODE}'   # live
    kubectl -n lab-stale-config-env exec deployment/checkout -- env | grep PAYMENT                    # PAYMENT_MODE=disabled

Env vars are read once, when the container starts. Roll the pods:

```bash
kubectl -n lab-stale-config-env rollout restart deployment/checkout
kubectl -n lab-stale-config-env rollout status deployment/checkout --timeout=60s
```
