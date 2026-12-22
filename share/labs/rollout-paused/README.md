# Release not deployed: the rollout is paused

In namespace `lab-rollout-paused`, version 2 of the `api` Deployment was
applied this morning (`APP_VERSION=2`). The pods still run version 1, and
there is no error anywhere.

Mission: find out why the new version is not rolled out, and roll it out.

Done when: every `api` pod runs `APP_VERSION=2` and
`kubectl -n lab-rollout-paused rollout status deployment/api` succeeds.
