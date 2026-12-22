# Rollout never completes: minReadySeconds

In namespace `lab-min-ready-seconds`, the new pod of the `api` Deployment
has been Ready for minutes, yet `kubectl rollout status` keeps waiting
and the Deployment never reports it as available.

Mission: make the rollout complete. Keep a small safety delay of at most
10 seconds before a pod counts as available.

Done when: `kubectl -n lab-min-ready-seconds rollout status deployment/api`
succeeds.
