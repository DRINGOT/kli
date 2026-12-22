First fault: `kubectl describe pod <pod>` shows the image that cannot be
pulled. Fix it with `kubectl set image`.
---
The new pod is Running but still 0/1. Read the probe events, then the
logs: what file does the app write, what file does the probe test?
---
Point the probe at `/tmp/ready`: JSON patch on
`/spec/template/spec/containers/0/readinessProbe/exec/command`.
