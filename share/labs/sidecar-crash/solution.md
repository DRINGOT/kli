# Solution

The app is fine, the sidecar is not:

    kubectl -n lab-sidecar-crash logs deployment/shop -c log-shipper --previous
    FATAL: SHIP_TO is not set

Set the variable on that container only:

```bash
kubectl -n lab-sidecar-crash set env deployment/shop -c log-shipper SHIP_TO=http://logs.internal:9000
```
