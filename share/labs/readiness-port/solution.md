# Solution

The probe and the app disagree on the port:

    kubectl -n lab-readiness-port describe pod -l app=docs   # Readiness probe failed: dial tcp ...:80: connect: connection refused
    kubectl -n lab-readiness-port logs deployment/docs       # serving on :8080

```bash
kubectl -n lab-readiness-port patch deployment docs --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/tcpSocket/port","value":8080}]'
```
