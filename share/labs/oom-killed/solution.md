# Solution

The last state of the container gives the cause:

    kubectl -n lab-oom-killed describe pod -l app=cache
    Last State: Terminated, Reason: OOMKilled, Exit Code: 137
    Limits: memory: 32Mi

The app loads 48 MB, its limit is 32Mi. Give it room:

```bash
kubectl -n lab-oom-killed set resources deployment/cache --requests=memory=64Mi --limits=memory=128Mi
```
