# Solution

The app finds an empty version, because the label it is read from is gone:

    kubectl -n lab-downward-api-label logs deployment/tracker --previous   # FATAL: APP_VERSION is empty
    kubectl -n lab-downward-api-label get pods --show-labels               # app=tracker only

Put the label back on the pod template:

```bash
kubectl -n lab-downward-api-label patch deployment tracker -p '{"spec":{"template":{"metadata":{"labels":{"version":"2.4.1"}}}}}'
```
