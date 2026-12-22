# Solution

The image tag does not exist; once it is fixed, the probe fails too:

    kubectl -n lab-image-then-probe describe pod -l app=invoice   # Failed to pull image "busybox:1.63"
    kubectl -n lab-image-then-probe logs deployment/invoice       # ready marker: /tmp/ready
    # Readiness probe failed: cat: can't open '/tmp/healthy'

Fix both in the pod template:

```bash
kubectl -n lab-image-then-probe set image deployment/invoice invoice=busybox:1.36
kubectl -n lab-image-then-probe patch deployment invoice --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/exec/command","value":["cat","/tmp/ready"]}]'
```
