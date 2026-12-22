`kubectl get job import` shows no activity. `kubectl describe job import`
shows its conditions and fields.
---
`Suspended`: a suspended Job creates no pod until it is resumed
(`spec.suspend`).
---
`kubectl patch job import -p '{"spec":{"suspend":false}}'`.
