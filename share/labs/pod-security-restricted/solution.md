# Solution

The admission lists what the pod lacks:

    kubectl -n lab-pod-security-restricted describe replicaset -l app=ledger
    violates PodSecurity "restricted:latest": allowPrivilegeEscalation != false, unrestricted capabilities,
    runAsNonRoot != true, seccompProfile ...

Add a compliant security context:

```bash
kubectl -n lab-pod-security-restricted patch deployment ledger -p '{"spec":{"template":{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}},"containers":[{"name":"ledger","securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}}}'
```
