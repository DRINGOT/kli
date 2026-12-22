# Solution

Nodes are cluster-scoped, so the namespaced Role has no effect on them:

    kubectl auth can-i list nodes --as=system:serviceaccount:lab-rbac-clusterrole-nodes:node-watcher   # no
    kubectl api-resources --namespaced=false | grep nodes

Grant it cluster-wide, read-only:

```bash
kubectl create clusterrole lab-node-watcher --verb=get,list,watch --resource=nodes
kubectl create clusterrolebinding lab-node-watcher --clusterrole=lab-node-watcher --serviceaccount=lab-rbac-clusterrole-nodes:node-watcher
```
