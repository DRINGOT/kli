# Solution

The new ReplicaSet never gets a Ready pod: its image cannot be pulled.

    kubectl -n lab-rollout-undo get replicasets -o wide
    kubectl -n lab-rollout-undo describe pod -l app=web | grep -A1 Failed   # registry.invalid/web:2.0
    kubectl -n lab-rollout-undo rollout history deployment/web             # 1: release 1, 2: release 2

Roll back to the previous revision, then wait for it:

```bash
kubectl -n lab-rollout-undo rollout undo deployment/web
kubectl -n lab-rollout-undo rollout status deployment/web --timeout=60s
```
