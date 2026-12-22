# Solution

The readiness probe fails on name resolution, and the Service has another
name and port:

    kubectl -n lab-wrong-svc-dns describe pod -l app=frontend
    Readiness probe failed: wget: bad address 'backend-svc:8080'
    kubectl -n lab-wrong-svc-dns get service backend     # backend  ClusterIP  ...  80/TCP

Point the frontend at the Service name and port:

```bash
kubectl -n lab-wrong-svc-dns set env deployment/frontend BACKEND_URL=http://backend/ping
```

`http://backend.lab-wrong-svc-dns.svc.cluster.local/ping` works too, also
from other namespaces.
