`kubectl describe pod <pod>`: FailedScheduling talks about the spread
constraint and node labels.
---
The constraint groups nodes by `topology.kubernetes.io/zone`. A node
without that label is not a candidate at all with `DoNotSchedule`:
`kubectl get nodes -L topology.kubernetes.io/zone`.
---
Spread over a label the nodes have (`kubernetes.io/hostname`), or make it
`whenUnsatisfiable: ScheduleAnyway`.
