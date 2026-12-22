A Pending pod has not been scheduled. The scheduler explains itself in the
pod events: `kubectl describe pod <pod>`, look for FailedScheduling.
---
The message mentions an untolerated taint. See the taints of the nodes:
`kubectl describe nodes | grep -A2 Taints`.
---
Either remove the taint (`kubectl taint nodes --all <key>:<effect>-`, note
the trailing dash) or add a matching toleration to the pod template of the
Deployment.
