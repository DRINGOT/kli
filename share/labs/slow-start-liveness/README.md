# Restart loop: liveness kills a slow starter

The `search` Deployment in namespace `lab-slow-start-liveness` loads its
index for about 12 seconds before serving HTTP. It is restarted before it
ever gets there.

Mission: let the app start, and keep the same liveness probe for when it
runs (do not loosen it).

Done when: `kubectl -n lab-slow-start-liveness get deployment search` shows
1/1, with no restart.
