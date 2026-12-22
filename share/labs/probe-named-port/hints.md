`kubectl describe pod <pod>`: the probe does not even reach the app.
Read the exact message.
---
A named probe port is resolved from the `ports` of the container. Compare
the probe port with `kubectl get deployment quote -o jsonpath='{.spec.template.spec.containers[0].ports}'`.
---
Use the declared name: JSON patch on
`/spec/template/spec/containers/0/readinessProbe/httpGet/port` with `web`.
