# Solution

The probe of `kv-0` fails, and `kv-1` waits for it:

    kubectl -n lab-sts-broken-rollout describe pod kv-0   # Readiness probe failed: can't open '/tmp/healthy'

Fix the template, then replace the broken pod: the controller will not
roll a pod that never became Ready.

```bash
kubectl -n lab-sts-broken-rollout patch statefulset kv --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/exec/command","value":["cat","/tmp/ready"]}]'
kubectl -n lab-sts-broken-rollout delete pod kv-0
```
