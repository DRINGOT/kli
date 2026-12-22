The app says why it stops: `kubectl logs <pod> --previous`.
---
It wants `/etc/proxy/proxy.conf`. See where the ConfigMap lands:
`kubectl describe pod <pod>`, under `Mounts`.
---
Mount the volume where the app reads it, with `kubectl edit deployment
proxy` or a JSON patch on
`/spec/template/spec/containers/0/volumeMounts/0/mountPath`.
