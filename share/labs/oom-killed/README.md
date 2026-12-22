# OOMKilled: memory limit too low

The `cache` Deployment in namespace `lab-oom-killed` loads a 48 MB dataset
in memory when it starts. Since the last release its pod restarts over and
over and never becomes Ready.

Mission: find out what kills the container, and fix the Deployment so that
its pod stays up.

Done when: `kubectl -n lab-oom-killed get deployment cache` shows 1/1.
