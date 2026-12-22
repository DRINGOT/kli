# CrashLoopBackOff caused by a bad environment variable

The `api` Deployment in namespace `lab-crashloop-env` was just released and
never becomes Ready: its pod is in CrashLoopBackOff.

Mission: find out why the container exits, and fix the Deployment so that
its pod is Running and Ready.

Done when: `kubectl -n lab-crashloop-env get deployment api` shows 1/1.
