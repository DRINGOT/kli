`kubectl describe pod <pod>`: read the exact `Readiness probe errored`
message.
---
`executable file not found in $PATH`: an exec probe runs inside the
container image, and this image has no curl. busybox has `wget`.
---
Replace the probe command with `["wget", "-q", "-O", "/dev/null",
"http://localhost:8080/"]` (JSON patch on
`/spec/template/spec/containers/0/readinessProbe/exec/command`).
