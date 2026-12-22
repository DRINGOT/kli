# Pod never Ready: probe on an undeclared port name

In namespace `lab-probe-named-port`, the `quote` pod serves HTTP and its
readiness probe was "made more readable" with a port name. Since then the
pod stays 0/1 READY.

Mission: make the pod Ready. Keep an HTTP readiness probe that uses a port
name.

Done when: `kubectl -n lab-probe-named-port get deployment quote` shows 1/1.
