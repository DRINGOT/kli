# Rollback lands on another bad release

In namespace `lab-rollout-undo-two-back`, the `web` Deployment had a bad
release, then a hotfix on top of it. The rollout is stuck. The on-call
already knows `kubectl rollout undo`, and it did not help last time.

Mission: go back to the last release that worked, with the rollout
history.

Done when: `kubectl -n lab-rollout-undo-two-back rollout status
deployment/web` succeeds and the pods run `busybox:1.36`.
