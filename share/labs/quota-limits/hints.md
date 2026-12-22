No pod at all means the ReplicaSet could not create one. The reason is in
its events: `kubectl describe replicaset -l app=worker`.
---
`forbidden: failed quota: compute: must specify limits.cpu ...`. When a
quota covers a resource, every new pod must declare it. See
`kubectl describe resourcequota compute`.
---
Give the container requests and limits that fit the quota:
`kubectl set resources deployment/worker --requests=cpu=...,memory=...
--limits=cpu=...,memory=...`.
