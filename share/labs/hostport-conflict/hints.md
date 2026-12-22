`kubectl describe pod <pending pod>`: read FailedScheduling.
---
`didn't have free ports for the requested pod ports`: a `hostPort` can
be used by one pod per node. See `ports` in the Deployment.
---
Remove the hostPort: JSON patch `remove` on
`/spec/template/spec/containers/0/ports/0/hostPort`.
