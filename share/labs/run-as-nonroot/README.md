# CreateContainerConfigError: runAsNonRoot on a root image

The security team hardened the `api` Deployment in namespace
`lab-run-as-nonroot`: its containers must never run as root. Since then
its pod is stuck and the container is never created.

Mission: make the pod start while keeping `runAsNonRoot: true`.

Done when: `kubectl -n lab-run-as-nonroot get deployment api` shows 1/1.
