`kubectl auth can-i list nodes --as=system:serviceaccount:<ns>:node-watcher`.
Is `nodes` a namespaced resource? `kubectl api-resources --namespaced=false`.
---
A Role only grants rights inside its namespace, and nodes belong to no
namespace. Cluster-scoped resources need a ClusterRole bound with a
ClusterRoleBinding.
---
`kubectl create clusterrole lab-node-watcher --verb=get,list,watch
--resource=nodes`, then `kubectl create clusterrolebinding
lab-node-watcher --clusterrole=lab-node-watcher
--serviceaccount=<ns>:node-watcher`.
