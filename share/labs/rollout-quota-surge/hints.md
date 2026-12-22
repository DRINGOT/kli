No new pod and nothing Pending: the new ReplicaSet could not create its
pod. `kubectl describe replicaset` on the newest one.
---
`exceeded quota: pods`. A rolling update first adds `maxSurge` pods
(25% rounded up: 1), then removes old ones. With 2 running pods and a
quota of 2, the surge pod is refused.
---
Roll by replacing instead of adding: `maxSurge: 0`, `maxUnavailable: 1`
in `spec.strategy.rollingUpdate`.
