# Solution

The init container explains what it waits for, and nothing exposes the database:

    kubectl -n lab-init-wait-svc logs deployment/app -c wait-for-db   # waiting for service db.lab-init-wait-svc.svc.cluster.local
    kubectl -n lab-init-wait-svc get services                         # No resources found

Create the Service the app expects; the init container sees it on its next try:

```bash
kubectl -n lab-init-wait-svc expose deployment postgres --name=db --port=5432
```
