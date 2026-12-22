`kubectl describe job backup` shows the attempts and the reason of the
failure. Each attempt left a pod: `kubectl get pods -l app=backup`.
---
Read the output of a failed attempt: `kubectl logs <pod>`. tar names the
file it could not find.
---
The pod template of a Job cannot be changed. Delete the Job, then create a
corrected one, for example `kubectl create job backup --image=busybox:1.36
-- sh -c '<fixed command>'`.
