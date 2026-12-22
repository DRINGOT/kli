# Solution

The events show the liveness probe killing a healthy container:

    kubectl -n lab-liveness-port describe pod -l app=web
    Liveness probe failed: Get "http://10.244.0.12:80/": connect: connection refused
    kubectl -n lab-liveness-port logs deployment/web     # listening on :8080

The probe checks port 80, httpd listens on 8080. Use the named port:

```bash
kubectl -n lab-liveness-port patch deployment web --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/livenessProbe/httpGet/port","value":"http"}]'
```
