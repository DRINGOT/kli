# Solution

The Service targets a port name that no container declares, so its
endpoints have addresses but no port:

    kubectl -n lab-svc-port-name describe service api          # TargetPort: http/TCP
    kubectl -n lab-svc-port-name get endpointslices -o yaml     # ports: null
    kubectl -n lab-svc-port-name get deployment api -o jsonpath='{.spec.template.spec.containers[0].ports}'
    [{"containerPort":8080,"name":"web","protocol":"TCP"}]

Point the Service at the port name the pods expose:

```bash
kubectl -n lab-svc-port-name patch service api --type=json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":"web"}]'
```
