The container does not crash on its own: something kills it. The pod
events say who: `kubectl describe pod <pod>`.
---
`Liveness probe failed: ... connection refused`, then `Container web failed
liveness probe, will be restarted`. Which port does the probe check, and
which port does httpd listen on (see the logs and `containerPort`)?
---
Point the probe at the served port, with `kubectl edit deployment web` or a
JSON patch on `/spec/template/spec/containers/0/livenessProbe/httpGet/port`.
