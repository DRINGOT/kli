# CrashLoopBackOff: volume mounted read-only

The `collector` Deployment in namespace `lab-volume-readonly` writes its
buffer to the volume mounted at `/buffer`. It crashes at start.

Mission: find out why the app cannot write, and fix the Deployment.

Done when: `kubectl -n lab-volume-readonly get deployment collector` shows 1/1.
