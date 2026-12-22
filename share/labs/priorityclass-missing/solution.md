# Solution

The admission refuses the pods:

    kubectl -n lab-priorityclass-missing describe replicaset -l app=indexer
    Error creating: pods "indexer-..." is forbidden: no PriorityClass with name batch-critical was found

Run at the default priority:

```bash
kubectl -n lab-priorityclass-missing patch deployment indexer --type=json -p '[{"op":"remove","path":"/spec/template/spec/priorityClassName"}]'
```
