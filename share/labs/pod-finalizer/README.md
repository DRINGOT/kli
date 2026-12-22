# Pod stuck in Terminating: a finalizer

In namespace `lab-pod-finalizer`, the `legacy-worker` pod was deleted
hours ago and is still listed as Terminating. Its container is gone. The
controller that owned its finalizer was uninstalled last month.

Mission: get rid of the pod for good.

Done when: `kubectl -n lab-pod-finalizer get pod legacy-worker` says NotFound.
