# Solution

The Service selects a label that the pods do not have:

    kubectl -n lab-svc-extra-selector describe service web   # Selector: app=web,tier=frontend
    kubectl -n lab-svc-extra-selector get pods --show-labels # app=web,...

Drop the extra key from the selector:

```bash
kubectl -n lab-svc-extra-selector patch service web --type=json -p '[{"op":"remove","path":"/spec/selector/tier"}]'
```
