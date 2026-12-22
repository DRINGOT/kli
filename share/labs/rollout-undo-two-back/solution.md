# Solution

Only revision 1 has a working image:

    kubectl -n lab-rollout-undo-two-back rollout history deployment/web
    1  release 1
    2  release 2
    3  hotfix: LOG_LEVEL=debug
    kubectl -n lab-rollout-undo-two-back rollout history deployment/web --revision=2   # registry.invalid/web:2.0

A plain undo would land on revision 2. Go straight to revision 1:

```bash
kubectl -n lab-rollout-undo-two-back rollout undo deployment/web --to-revision=1
kubectl -n lab-rollout-undo-two-back rollout status deployment/web --timeout=60s
```
