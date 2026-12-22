`kubectl describe pod <pod>`: `Liveness probe failed`, then `will be
restarted`. Compare the probe timing with how long the app takes to
start (`kubectl logs <pod>`).
---
Liveness starts checking after `initialDelaySeconds` and kills after
`failureThreshold` failures. A `startupProbe` holds liveness back until
the app has started once.
---
Add a `startupProbe` on the same HTTP port with enough room, for example
`periodSeconds: 2, failureThreshold: 30`.
