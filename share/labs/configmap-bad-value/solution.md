# Solution

The logs name the bad value and the accepted ones:

    kubectl -n lab-configmap-bad-value logs deployment/search --previous
    FATAL: LOG_LEVEL='verbose' (expected: debug, info, warn, error)

Fix the ConfigMap, then restart so that new pods read it:

```bash
kubectl -n lab-configmap-bad-value patch configmap search-config --type=merge -p '{"data":{"LOG_LEVEL":"debug"}}'
kubectl -n lab-configmap-bad-value rollout restart deployment/search
```
