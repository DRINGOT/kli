# Solution

The ReplicaSet events give the cause, the LimitRange gives the bound:

    kubectl -n lab-limitrange-max describe replicaset -l app=report
    Error creating: pods "report-..." is forbidden: maximum memory usage per Container is 256Mi, but limit is 1Gi
    kubectl -n lab-limitrange-max describe limitrange container-limits

Bring the limit within the policy; the new template gets a fresh ReplicaSet:

```bash
kubectl -n lab-limitrange-max set resources deployment/report --limits=cpu=200m,memory=256Mi
```
