# CrashLoopBackOff: typo in the container command

The `poller` Deployment in namespace `lab-command-typo` was edited by hand
last night. Its pod now restarts in a loop.

Mission: find the mistake and fix the Deployment.

Done when: `kubectl -n lab-command-typo get deployment poller` shows 1/1.
