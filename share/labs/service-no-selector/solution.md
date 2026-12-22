# Solution

The Service selects nothing:

    kubectl -n lab-service-no-selector describe service catalog   # Selector: <none>, Endpoints: <none>

Give it the label of the pods:

```bash
kubectl -n lab-service-no-selector set selector service catalog 'app=catalog'
```
