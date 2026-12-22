# Solution

The Deployment asks for zero replicas, so the Service has no endpoint:

    kubectl -n lab-scaled-to-zero get deployment frontend    # READY 0/0
    kubectl -n lab-scaled-to-zero describe service frontend  # Endpoints: <none>

Scale it back up:

```bash
kubectl -n lab-scaled-to-zero scale deployment/frontend --replicas=2
```
