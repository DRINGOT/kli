`kubectl describe pod <pod>`: look at the `Readiness probe failed` events.
---
The probe connects to a port that nothing listens on. The app logs the
port it uses: `kubectl logs <pod>`.
---
Point the probe at the right port: JSON patch on
`/spec/template/spec/containers/0/readinessProbe/tcpSocket/port`.
