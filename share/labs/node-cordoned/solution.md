# Solution

The nodes are still cordoned after the maintenance:

    kubectl get nodes      # Ready,SchedulingDisabled
    kubectl -n lab-node-cordoned describe pod -l app=ledger   # 1 node(s) were unschedulable

Uncordon them:

```bash
kubectl uncordon -l kubernetes.io/os=linux
```
