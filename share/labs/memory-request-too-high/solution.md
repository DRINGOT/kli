# Solution

No node has that much memory:

    kubectl -n lab-memory-request-too-high describe pod -l app=analytics   # 0/1 nodes are available: 1 Insufficient memory.

```bash
kubectl -n lab-memory-request-too-high set resources deployment/analytics --requests=memory=64Mi --limits=memory=128Mi
```
