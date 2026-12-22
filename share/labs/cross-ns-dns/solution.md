# Solution

The short name `inventory` is looked up in the namespace of the shop:

    kubectl -n lab-cross-ns-dns describe pod -l app=shop   # wget: bad address 'inventory'
    kubectl get service -A | grep inventory                # lab-cross-ns-dns-inventory  inventory

Qualify the name with the namespace:

```bash
kubectl -n lab-cross-ns-dns set env deployment/shop INVENTORY_URL=http://inventory.lab-cross-ns-dns-inventory.svc.cluster.local/stock
```
