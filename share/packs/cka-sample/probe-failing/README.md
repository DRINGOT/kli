# Pod never Ready: wrong readiness probe

CKA domain: Troubleshooting.

In namespace `lab-cka-sample-probe-failing`, the `api` pod is Running with
0 restarts, but READY stays at 0/1, so the Deployment never becomes
available.

Mission: make the pod Ready. The readiness probe must stay: fix it, do not
remove it.

Done when: `kubectl -n lab-cka-sample-probe-failing get deployment api` shows 1/1.
