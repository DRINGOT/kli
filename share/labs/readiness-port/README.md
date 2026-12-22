# Pod never Ready: readiness probe on the wrong port

In namespace `lab-readiness-port`, the `docs` pod is Running with no
restart, but stays at 0/1 READY.

Mission: make the pod Ready. Keep a readiness probe.

Done when: `kubectl -n lab-readiness-port get deployment docs` shows 1/1.
