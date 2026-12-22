# Solution

The probe asks for a page the app does not have:

    kubectl -n lab-probe-path-404 describe pod -l app=site   # Readiness probe failed: HTTP probe failed with statuscode: 404

```bash
kubectl -n lab-probe-path-404 patch deployment site --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/"}]'
```
