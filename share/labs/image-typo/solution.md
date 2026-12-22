# Solution

The pod events show the pull failure and the exact reference:

    kubectl -n lab-image-typo describe pod -l app=web
    Failed to pull image "busybox:1.36-musll": ... not found

The tag does not exist. Set the intended one; a new pod is rolled out:

```bash
kubectl -n lab-image-typo set image deployment/web web=busybox:1.36
```
