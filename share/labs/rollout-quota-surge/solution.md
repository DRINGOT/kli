# Solution

The surge pod is refused by the quota, so the rollout cannot start:

    kubectl -n lab-rollout-quota-surge describe replicaset   # exceeded quota: pods, requested: pods=1, used: pods=2, limited: pods=2

Replace one pod at a time instead of adding one:

```bash
kubectl -n lab-rollout-quota-surge patch deployment api -p '{"spec":{"strategy":{"rollingUpdate":{"maxSurge":0,"maxUnavailable":1}}}}'
kubectl -n lab-rollout-quota-surge rollout status deployment/api --timeout=90s
```
