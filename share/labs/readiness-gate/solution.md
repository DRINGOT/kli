# Solution

The pod waits for a condition that nothing will ever set:

    kubectl -n lab-readiness-gate get pods -o wide   # READINESS GATES 0/1
    kubectl -n lab-readiness-gate describe pod -l app=edge   # ContainersReady True, Ready False

```bash
kubectl -n lab-readiness-gate patch deployment edge --type=json -p '[{"op":"remove","path":"/spec/template/spec/readinessGates"}]'
```
