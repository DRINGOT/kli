# Pending pod: pod affinity matches nothing

In namespace `lab-pod-affinity-unmatched`, the `api` pod must run next to
the `redis` cache. The `redis` pod is Running; the `api` pod is Pending.

Mission: keep the co-location rule and get the `api` pod scheduled. Do not
change the `redis` Deployment.

Done when: `kubectl -n lab-pod-affinity-unmatched get deployment api` shows 1/1.
