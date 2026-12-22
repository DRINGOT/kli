# Solution

The ReplicaSet events give the cause:

    kubectl -n lab-missing-sa describe replicaset -l app=builder
    Error creating: pods "builder-..." is forbidden: error looking up service account lab-missing-sa/builder: serviceaccount "builder" not found

Create the account, then restart the rollout rather than wait for the next
retry of the ReplicaSet:

```bash
kubectl -n lab-missing-sa create serviceaccount builder
kubectl -n lab-missing-sa rollout restart deployment/builder
```
