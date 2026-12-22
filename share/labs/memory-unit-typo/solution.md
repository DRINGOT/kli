# Solution

The limit is a fraction of a byte, so the runtime cannot start the
container:

    kubectl -n lab-memory-unit-typo get deployment thumbs -o jsonpath='{.spec.template.spec.containers[0].resources}'
    {"limits":{"memory":"128m"},"requests":{"memory":"128m"}}
    kubectl -n lab-memory-unit-typo describe pod -l app=thumbs

```bash
kubectl -n lab-memory-unit-typo set resources deployment/thumbs --requests=memory=64Mi --limits=memory=128Mi
```
