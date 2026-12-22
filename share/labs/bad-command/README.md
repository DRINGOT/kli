# StartError: the container command does not exist

The `worker` Deployment in namespace `lab-bad-command` was ported from a
Debian-based image to `busybox:1.36`. Its pod never runs: the container
fails before the app prints anything.

Mission: find out why the container cannot start, and fix its command.

Done when: `kubectl -n lab-bad-command get deployment worker` shows 1/1.
