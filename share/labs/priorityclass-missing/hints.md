No pod at all: `kubectl describe replicaset -l app=indexer`.
---
`no PriorityClass with name batch-critical was found`. `kubectl get
priorityclasses` lists the ones that exist (they are cluster-wide).
---
Drop the field: `kubectl patch deployment indexer --type=json -p
'[{"op":"remove","path":"/spec/template/spec/priorityClassName"}]'`.
