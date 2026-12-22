# Solution

The pod is marked for deletion but held by a finalizer:

    kubectl -n lab-pod-finalizer get pod legacy-worker -o jsonpath='{.metadata.deletionTimestamp} {.metadata.finalizers}'
    2026-... ["kli.example.com/drain"]

Nobody will remove it: do it by hand.

```bash
kubectl -n lab-pod-finalizer patch pod legacy-worker --type=json -p '[{"op":"remove","path":"/metadata/finalizers"}]'
```
