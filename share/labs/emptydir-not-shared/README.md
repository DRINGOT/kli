# Sidecar sees nothing: two separate volumes

In namespace `lab-emptydir-not-shared`, the `app` container of the `web`
pod writes its access log to `/logs/access.log`, and the `tailer` sidecar
should read it from its own `/logs`. The sidecar never becomes Ready: it
sees no file.

Mission: make both containers share the log directory.

Done when: `kubectl -n lab-emptydir-not-shared get deployment web` shows 1/1.
