# Init:CrashLoopBackOff: the init container fails

The `app` pod in namespace `lab-init-crash` shows `Init:CrashLoopBackOff`.
`kubectl logs` on the pod returns an error about the container name.

Mission: find what the init container complains about, and fix it. The
schema version to migrate to is `12`.

Done when: `kubectl -n lab-init-crash get deployment app` shows 1/1.
