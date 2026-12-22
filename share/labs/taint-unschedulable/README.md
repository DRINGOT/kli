# Pending pod: every node is tainted

The `batch` Deployment in namespace `lab-taint-unschedulable` was created a
while ago and its pod is still Pending. Someone did maintenance on the
cluster earlier today.

Mission: find out why the scheduler places the pod nowhere, and get it
running. There is more than one valid fix.

Done when: `kubectl -n lab-taint-unschedulable get deployment batch` shows 1/1.
