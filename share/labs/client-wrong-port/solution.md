# Solution

The Service listens on 80 and forwards to 8080; the worker uses 8080:

    kubectl -n lab-client-wrong-port get service api    # 80/TCP

```bash
kubectl -n lab-client-wrong-port set env deployment/worker API_URL=http://api/
```
