# RBAC: a Role cannot grant nodes

In namespace `lab-rbac-clusterrole-nodes`, the `node-watcher` ServiceAccount
must list the nodes of the cluster. Someone created a Role and a
RoleBinding with `nodes` and `list`. It still gets `nodes is forbidden`.

Mission: grant the ServiceAccount the right to list nodes, and nothing
more. Name any cluster-wide object `lab-node-watcher`.

Done when: `kubectl auth can-i list nodes
--as=system:serviceaccount:lab-rbac-clusterrole-nodes:node-watcher` says yes.
