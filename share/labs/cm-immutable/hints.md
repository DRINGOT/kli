Try it: `kubectl patch configmap flags -p '{"data":{"NEW_CART":"on"}}'`,
and read the error.
---
`immutable: true` freezes `data` for good. The kubelet also stops
watching an immutable ConfigMap, so even a delete and recreate under the
same name is not a reliable way to roll out a change.
---
Immutable config is versioned: create a new immutable ConfigMap (for
example `flags-v2`) with the new value, and point the Deployment at it.
