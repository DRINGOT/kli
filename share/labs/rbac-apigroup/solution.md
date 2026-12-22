# Solution

The rule names the core API group, where no Deployment lives:

    kubectl -n lab-rbac-apigroup get role deployment-reader -o yaml   # apiGroups: [""], resources: [deployments]
    kubectl api-resources | grep deployments                         # deployments  deploy  apps/v1

```bash
kubectl -n lab-rbac-apigroup patch role deployment-reader --type=json -p '[{"op":"replace","path":"/rules/0/apiGroups","value":["apps"]}]'
kubectl -n lab-rbac-apigroup auth can-i list deployments.apps --as=system:serviceaccount:lab-rbac-apigroup:deployer
```
