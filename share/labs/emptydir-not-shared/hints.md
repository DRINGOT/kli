`kubectl describe pod <pod>`: compare the `Mounts` of both containers.
---
Each container mounts a different volume (`logs` and `tailer-logs`). An
emptyDir is shared only between containers that mount the same volume.
---
Point the sidecar mount at the `logs` volume: JSON patch on
`/spec/template/spec/containers/1/volumeMounts/0/name`.
