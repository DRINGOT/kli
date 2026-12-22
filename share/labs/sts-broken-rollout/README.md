# StatefulSet stuck: fixing the template is not enough

In namespace `lab-sts-broken-rollout`, the `kv` StatefulSet should run 2
replicas. `kv-0` is Running but never Ready, and `kv-1` was never
created.

Mission: get both replicas Ready. Keep a readiness probe.

Done when: `kubectl -n lab-sts-broken-rollout get statefulset kv` shows 2/2.
