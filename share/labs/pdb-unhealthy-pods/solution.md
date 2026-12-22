# Solution

The budget counts healthy pods, and none is Ready:

    kubectl -n lab-pdb-unhealthy-pods describe pdb web    # Current: 0, Desired: 1, Allowed disruptions: 0
    kubectl -n lab-pdb-unhealthy-pods describe pod -l app=web   # Readiness probe failed: can't open '/tmp/healthy'

Fix the readiness probe; once both pods are Ready, one may be evicted:

```bash
kubectl -n lab-pdb-unhealthy-pods patch deployment web --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/exec/command","value":["cat","/tmp/ready"]}]'
```
