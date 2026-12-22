Running but not Ready means the container is alive and its readiness probe
fails. `kubectl describe pod <pod>` shows the probe and its failures.
---
The probe runs `cat` on a file. The application logs say which file it
really creates: `kubectl logs <pod>`.
---
Change the probe command to the right file with `kubectl edit deployment
api`, or with a JSON patch on
`/spec/template/spec/containers/0/readinessProbe/exec/command`.
