# CrashLoopBackOff: no ServiceAccount token in the pod

The `operator` Deployment in namespace `lab-automount-token` talks to the
Kubernetes API with its ServiceAccount token. A security review changed a
setting; since then the pod crashes at start.

Mission: give this workload its token back, without changing the
ServiceAccount.

Done when: `kubectl -n lab-automount-token get deployment operator` shows 1/1.
