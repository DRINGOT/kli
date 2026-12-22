`kubectl get pod <pod> -o wide`: look at the READINESS GATES column.
Then `kubectl describe pod <pod>`, under Conditions.
---
A readiness gate adds a pod condition that some controller must set to
True. Nothing sets `lb.example.com/registered` on this cluster.
---
Remove the gate from the template: JSON patch `remove` on
`/spec/template/spec/readinessGates`.
