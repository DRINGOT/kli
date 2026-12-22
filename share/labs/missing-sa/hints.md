No pod at all: the ReplicaSet could not create one. Its events say why:
`kubectl describe replicaset -l app=builder`.
---
`serviceaccount "builder" not found`. List the accounts of the namespace:
`kubectl get serviceaccounts`.
---
Create it: `kubectl create serviceaccount builder`. The ReplicaSet retries
with a growing delay: `kubectl rollout restart deployment/builder` makes it
try now.
