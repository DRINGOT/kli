`kubectl describe pod <pod>`: the FailedScheduling event mentions the
nodes.
---
`node(s) were unschedulable`. `kubectl get nodes` shows
`SchedulingDisabled`: the nodes were cordoned and never uncordoned.
---
`kubectl uncordon <node>` (or `kubectl uncordon -l kubernetes.io/os=linux`).
