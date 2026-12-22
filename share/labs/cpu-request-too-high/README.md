# Pending pod: CPU request larger than any node

The `encoder` Deployment in namespace `lab-cpu-request-too-high` was sized
for a 64-core production node. On the lab cluster its pod stays Pending.

Mission: find out why the scheduler places the pod nowhere, and size it
for this cluster.

Done when: `kubectl -n lab-cpu-request-too-high get deployment encoder` shows 1/1.
