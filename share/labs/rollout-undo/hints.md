`kubectl rollout status deployment/web` waits forever. Compare the
ReplicaSets: `kubectl get replicasets -o wide`, and the new pod status.
---
The new pod cannot pull its image (`kubectl describe pod <pod>`). The
Deployment keeps every revision: `kubectl rollout history deployment/web`.
---
Go back to the previous revision: `kubectl rollout undo deployment/web`
(or `--to-revision=<n>`).
