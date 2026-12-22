`kubectl describe pod <pod>`: the events say what the kubelet could not
find to build the container.
---
`configmap "notifier-config" not found`. `kubectl get configmaps` lists
what exists.
---
Create it: `kubectl create configmap notifier-config
--from-literal=SMTP_HOST=... --from-literal=SMTP_PORT=...`, then
`kubectl rollout restart deployment/notifier`.
