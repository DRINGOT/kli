# Restart loop: liveness probe on the wrong port

The `web` pod in namespace `lab-liveness-port` becomes Ready, then gets
restarted every few seconds. Its RESTARTS counter keeps growing, yet the
logs show no error.

Mission: stop the restarts. The liveness probe must stay: fix it, do not
remove it.

Done when: `kubectl -n lab-liveness-port get pods` shows a Ready `web` pod
that no longer restarts.
