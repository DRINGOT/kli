A crashing container usually says why before it dies. Its last words are in
the logs of the previous instance: `kubectl logs <pod> --previous`.
---
The log names an environment variable and the values it accepts. Compare
with what the Deployment sets: `kubectl get deployment api -o yaml`, under
`spec.template.spec.containers[].env`.
---
`APP_MODE` is misspelled. Change it with `kubectl set env deployment/api
APP_MODE=<value>` or with `kubectl edit deployment api`.
