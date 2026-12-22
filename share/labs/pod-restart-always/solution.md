# Solution

The task succeeds, and the default `restartPolicy: Always` starts it again:

    kubectl -n lab-pod-restart-always logs migrate --previous     # migration done
    kubectl -n lab-pod-restart-always get pod migrate -o jsonpath='{.spec.restartPolicy}'   # Always

Replace the pod with a Job, which runs it to completion once:

```bash
kubectl -n lab-pod-restart-always delete pod migrate
kubectl -n lab-pod-restart-always create job migrate --image=busybox:1.36 -- sh -c 'echo applying migration 42; echo migration done'
```
