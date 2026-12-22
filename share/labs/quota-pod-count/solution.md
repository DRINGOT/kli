# Solution

The ReplicaSet events give the cause:

    kubectl -n lab-quota-pod-count describe replicaset -l app=queue
    Error creating: pods "queue-..." is forbidden: exceeded quota: pods-limit, requested: pods=1, used: pods=1, limited: pods=1

Raise the quota to the agreed 5 pods, then retry now:

```bash
kubectl -n lab-quota-pod-count patch resourcequota pods-limit --type=merge -p '{"spec":{"hard":{"pods":"5"}}}'
kubectl -n lab-quota-pod-count rollout restart deployment/queue
```
