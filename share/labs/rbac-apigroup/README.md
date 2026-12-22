# RBAC: right verbs, wrong apiGroup

In namespace `lab-rbac-apigroup`, the CI ServiceAccount `deployer` must
list the Deployments of its namespace. A Role `deployment-reader` and its
RoleBinding look correct, and `kubectl describe` shows the right verbs.
The CI still gets `deployments.apps is forbidden`.

Mission: fix the Role. Grant reading Deployments only.

Done when: `kubectl -n lab-rbac-apigroup auth can-i list deployments.apps
--as=system:serviceaccount:lab-rbac-apigroup:deployer` says yes.
