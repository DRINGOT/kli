# Pending pod: memory request larger than any node

The `analytics` Deployment in namespace `lab-memory-request-too-high` was
copied from a big-memory production pool. Its pod stays Pending.

Mission: size the pod for this cluster. 64Mi of memory is enough for it.

Done when: `kubectl -n lab-memory-request-too-high get deployment analytics` shows 1/1.
