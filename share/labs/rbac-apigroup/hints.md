Ask as the ServiceAccount: `kubectl auth can-i list deployments.apps
--as=system:serviceaccount:<namespace>:deployer`.
---
A rule matches on apiGroup, resource and verb together. `kubectl get role
deployment-reader -o yaml`: which group are Deployments in?
(`kubectl api-resources | grep deployments`)
---
Deployments are in `apps`, not in the core group `""`. JSON patch on
`/rules/0/apiGroups` with `["apps"]`.
