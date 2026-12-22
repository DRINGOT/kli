`kubectl logs <pod> --previous` says what the app refuses.
---
The value comes from `kubectl get configmap search-config -o yaml`.
Env vars are read when the container starts.
---
Patch the ConfigMap with an accepted value, then `kubectl rollout restart
deployment/search`.
