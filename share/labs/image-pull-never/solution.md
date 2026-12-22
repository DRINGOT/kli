# Solution

The pod events give the cause:

    kubectl -n lab-image-pull-never describe pod -l app=api
    Container image "busybox:1.37" is not present with pull policy of Never

Use the image that is already on the node:

```bash
kubectl -n lab-image-pull-never set image deployment/api api=busybox:1.36
```
