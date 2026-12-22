No pod: `kubectl describe replicaset -l app=ledger`. The admission
message lists every violation.
---
`restricted` wants: `runAsNonRoot: true` (with a non-root uid for this
image), `seccompProfile: RuntimeDefault`, `allowPrivilegeEscalation:
false`, and `capabilities: drop: ["ALL"]`.
---
Set the pod `securityContext` (runAsNonRoot, runAsUser, seccompProfile)
and the container `securityContext` (allowPrivilegeEscalation,
capabilities) with one `kubectl patch`.
