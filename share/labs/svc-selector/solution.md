# Solution

The Service has no endpoints, and its selector does not match the pods:

    kubectl -n lab-svc-selector describe service shop      # Selector: app=shop-frontend, Endpoints: <none>
    kubectl -n lab-svc-selector get pods --show-labels     # app=shop

Point the selector at the label the pods really carry:

```bash
kubectl -n lab-svc-selector patch service shop --type=merge -p '{"spec":{"selector":{"app":"shop"}}}'
```
