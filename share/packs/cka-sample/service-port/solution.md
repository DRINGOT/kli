# Solution

The Service forwards port 80 to 8000, the server listens on 8080:

    kubectl -n lab-cka-sample-service-port describe service web   # TargetPort: 8000/TCP
    kubectl -n lab-cka-sample-service-port get deployment web -o yaml | grep -n 'httpd\|containerPort'

Fix the `targetPort`:

```bash
kubectl -n lab-cka-sample-service-port patch service web --type=json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":8080}]'
```
