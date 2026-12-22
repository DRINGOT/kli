# Stuck rollout: roll back a bad release

In namespace `lab-rollout-undo`, release 2 of the `web` Deployment went out
ten minutes ago. The old pods still serve traffic, but the rollout never
finishes and the on-call wants the previous release back now.

Mission: find out why the rollout is stuck, and roll back to the previous
revision with the rollout history, not by hand-editing the image.

Done when: `kubectl -n lab-rollout-undo rollout status deployment/web`
succeeds and the pods run `busybox:1.36` again.
