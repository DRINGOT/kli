# Solution

The alias points to a name that does not exist:

    kubectl -n lab-svc-externalname get service payments    # EXTERNAL-IP payments-api.lab-svc-externalname.svc.cluster.local
    kubectl -n lab-svc-externalname get services            # payment-api

```bash
kubectl -n lab-svc-externalname patch service payments -p '{"spec":{"externalName":"payment-api.lab-svc-externalname.svc.cluster.local"}}'
```
