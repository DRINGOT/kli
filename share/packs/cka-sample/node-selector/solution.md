# Solution

The pod events explain the Pending state:

    kubectl -n lab-cka-sample-node-selector describe pod -l app=cache
    0/1 nodes are available: 1 node(s) didn't match Pod's node affinity/selector

The template requires `disktype=ssd` and no node has that label. Here the
constraint is not needed, so remove it:

```bash
kubectl -n lab-cka-sample-node-selector patch deployment cache --type=json -p '[{"op":"remove","path":"/spec/template/spec/nodeSelector"}]'
```

The other valid fix keeps the constraint and labels a node:
`kubectl label node <node> disktype=ssd`.
