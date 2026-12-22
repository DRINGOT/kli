# Solution

The kubelet cannot resolve the port name of the probe:

    kubectl -n lab-probe-named-port describe pod -l app=quote   # Readiness probe errored: ... port "http" not found
    kubectl -n lab-probe-named-port get deployment quote -o jsonpath='{.spec.template.spec.containers[0].ports}'
    [{"containerPort":8080,"name":"web","protocol":"TCP"}]

```bash
kubectl -n lab-probe-named-port patch deployment quote --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/port","value":"web"}]'
```
