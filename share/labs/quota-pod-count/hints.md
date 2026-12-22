Missing pods are explained by the ReplicaSet: `kubectl describe
replicaset -l app=queue`.
---
`exceeded quota: pods ... limited: pods=1`. `kubectl describe
resourcequota` shows the used and hard values.
---
Raise the limit to 5: `kubectl patch resourcequota pods-limit --type=merge
-p '{"spec":{"hard":{"pods":"5"}}}'`, then `kubectl rollout restart
deployment/queue` so the ReplicaSet does not wait for its next retry.
