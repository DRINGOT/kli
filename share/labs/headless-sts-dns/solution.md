# Solution

The governing Service of the StatefulSet does not exist:

    kubectl -n lab-headless-sts-dns get statefulset db -o jsonpath='{.spec.serviceName}'   # db-headless
    kubectl -n lab-headless-sts-dns get services                                         # db only

Create it, headless:

```bash
kubectl -n lab-headless-sts-dns apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: db-headless
spec:
  clusterIP: None
  selector: {app: db}
  ports:
    - {port: 8080}
YAML
```
