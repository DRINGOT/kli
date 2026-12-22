# Solution

The previous container logs give the cause:

    kubectl -n lab-crashloop-env logs deployment/api --previous
    FATAL: unsupported APP_MODE='prodcution' (expected: production or staging)

The value of `APP_MODE` has a typo. Fix it; the Deployment rolls out a new pod:

```bash
kubectl -n lab-crashloop-env set env deployment/api APP_MODE=production
```
