# Pod 1/2: the sidecar crashes

In namespace `lab-sidecar-crash`, the `shop` pods show READY 1/2 and
their RESTARTS grow. `kubectl logs` on the pod only shows a healthy app.

Mission: find the failing container and fix it. It must ship logs to
`http://logs.internal:9000`.

Done when: `kubectl -n lab-sidecar-crash get deployment shop` shows 1/1.
