No pod at all: the ReplicaSet could not create one. Read its events:
`kubectl describe replicaset -l app=report`.
---
The admission says the memory limit is above a maximum. Namespace-wide
bounds live in a LimitRange: `kubectl describe limitrange`.
---
Lower the container limit to the maximum or below:
`kubectl set resources deployment/report --limits=memory=<size>`.
