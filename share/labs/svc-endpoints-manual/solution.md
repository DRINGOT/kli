# Solution

The Service has no selector, and its only endpoint is a hand-written,
stale address:

    kubectl -n lab-svc-endpoints-manual describe service legacy-db   # Selector: <none>, Endpoints: 10.244.255.250:8080
    kubectl -n lab-svc-endpoints-manual get endpointslices --show-labels

Let the control plane manage the endpoints, then remove the manual slice:

```bash
kubectl -n lab-svc-endpoints-manual set selector service legacy-db app=db
kubectl -n lab-svc-endpoints-manual delete endpointslice legacy-db-external
```
