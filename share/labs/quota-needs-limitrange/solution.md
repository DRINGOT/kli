# Solution

The quota requires requests and limits, the vendor chart sets none:

    kubectl -n lab-quota-needs-limitrange describe replicaset -l app=vendor-agent
    failed quota: compute: must specify limits.cpu for: vendor-agent; limits.memory ...

A LimitRange gives every container default values at admission, without
touching the Deployment:

```bash
kubectl -n lab-quota-needs-limitrange apply -f - <<'YAML'
apiVersion: v1
kind: LimitRange
metadata:
  name: defaults
spec:
  limits:
    - type: Container
      default: {cpu: 200m, memory: 128Mi}
      defaultRequest: {cpu: 50m, memory: 32Mi}
YAML
kubectl -n lab-quota-needs-limitrange rollout restart deployment/vendor-agent
```
