# Stuck rollout: no room to surge under a pod quota

In namespace `lab-rollout-quota-surge`, version 2 of the `api` Deployment
(`VERSION=2`) was applied. The 2 old pods still run, no new pod appears,
and no pod is Pending. The namespace quota of 2 pods is a hard rule.

Mission: roll out version 2 within the quota, without an outage of both
pods at once.

Done when: `kubectl -n lab-rollout-quota-surge rollout status
deployment/api` succeeds and the pods run `VERSION=2`.
