`kubectl describe pod <shop pod>`: the probe fails on name resolution.
---
A short Service name resolves only in the namespace of the pod (look at
`search` in `kubectl exec deploy/shop -- cat /etc/resolv.conf`). The
Service is elsewhere: `kubectl get svc -A | grep inventory`.
---
Use `<service>.<namespace>` (or the full
`<service>.<namespace>.svc.cluster.local`): `kubectl set env
deployment/shop INVENTORY_URL=...`.
