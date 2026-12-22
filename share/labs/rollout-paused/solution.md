# Solution

The spec has the new version, but the Deployment is paused:

    kubectl -n lab-rollout-paused describe deployment api
    Progressing   Unknown   DeploymentPaused
    kubectl -n lab-rollout-paused get deployment api -o jsonpath='{.spec.paused}'   # true

Resume the rollout and wait for it:

```bash
kubectl -n lab-rollout-paused rollout resume deployment/api
kubectl -n lab-rollout-paused rollout status deployment/api --timeout=60s
```
