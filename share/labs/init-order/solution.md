# Solution

The first init container waits for a file that only the second one
writes, and the second never starts:

    kubectl -n lab-init-order logs deployment/site -c validate-config   # waiting for /work/site.conf
    kubectl -n lab-init-order get deployment site -o jsonpath='{.spec.template.spec.initContainers[*].name}'   # validate-config render-config

Render first, validate second:

```bash
kubectl -n lab-init-order patch deployment site --type=json -p '[{"op":"move","from":"/spec/template/spec/initContainers/1","path":"/spec/template/spec/initContainers/0"}]'
```
