# Solution

The events show the failing probe, the logs show the file the app writes:

    kubectl -n lab-cka-sample-probe-failing describe pod -l app=api   # Readiness probe failed: cat: can't open '/tmp/healthy'
    kubectl -n lab-cka-sample-probe-failing logs -l app=api           # api up, ready marker: /tmp/ready

Point the probe at the right file:

```bash
kubectl -n lab-cka-sample-probe-failing patch deployment api --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/exec/command","value":["cat","/tmp/ready"]}]'
```
