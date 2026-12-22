`kubectl describe replicaset -l app=vendor-agent`: the quota refuses pods
that do not declare their resources.
---
The pods cannot get resources from the Deployment. Something in the
namespace can fill them in at admission time: a LimitRange with
`default` and `defaultRequest`.
---
Create a LimitRange for containers (defaults within the quota), then
`kubectl rollout restart deployment/vendor-agent` so the ReplicaSet tries
again now.
