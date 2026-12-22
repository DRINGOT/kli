`kubectl describe pod <pod>`: the probe reaches the app, and gets an
HTTP status code back.
---
`statuscode: 404`: the probe path does not exist. The app only serves `/`.
---
JSON patch on `/spec/template/spec/containers/0/readinessProbe/httpGet/path`.
