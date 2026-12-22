# RBAC: a ServiceAccount cannot list pods

In namespace `lab-rbac-rolebinding`, the `monitor` app runs with the
ServiceAccount `monitor` and must list the pods of its namespace. Its calls
are refused with `pods is forbidden`, although a Role and a RoleBinding
were created for it.

Mission: find out why the permission does not apply, and fix the RBAC
objects. Do not grant more than reading pods.

Done when: `kubectl -n lab-rbac-rolebinding auth can-i list pods
--as=system:serviceaccount:lab-rbac-rolebinding:monitor` says yes.
