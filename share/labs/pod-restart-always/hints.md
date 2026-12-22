`kubectl describe pod migrate`: `Last State: Terminated, Reason:
Completed, Exit Code: 0`, then a restart. Look at `restartPolicy` in
`kubectl get pod migrate -o yaml`.
---
A pod restarts its containers forever with `restartPolicy: Always` (the
default), even after success. Run-to-completion work belongs in a Job.
---
`kubectl delete pod migrate`, then `kubectl create job migrate
--image=busybox:1.36 -- sh -c '...'` with the same command.
