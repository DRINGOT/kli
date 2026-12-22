`kubectl describe pvc archive`, then compare with the volume:
`kubectl get pv`.
---
A claim binds to a volume of the same class whose capacity is at least
the request, with a compatible access mode. Compare CAPACITY and the
request.
---
The request is larger than the volume. Requests cannot shrink: scale the
Deployment to 0, recreate the claim with `1Gi` (class `manual`), scale
back to 1.
