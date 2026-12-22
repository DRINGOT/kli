`kubectl describe service payments` has no endpoints; compare its
selector with `kubectl get pods --show-labels`.
---
Changing only the template labels is refused: they must match
`spec.selector`, and `spec.selector` of a Deployment is immutable. Try
`kubectl edit` to see the error.
---
Recreate the Deployment: export it (`kubectl get deployment payments -o
yaml`), change both labels, `kubectl delete deployment payments`, then
apply the new manifest.
