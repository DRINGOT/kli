`kubectl get cronjob report` shows the schedule, the last schedule time,
and one more column worth reading.
---
SUSPEND is True: the controller creates no Job while a CronJob is
suspended. See `spec.suspend` in `kubectl get cronjob report -o yaml`.
---
Resume it with `kubectl patch cronjob report -p '{"spec":{"suspend":false}}'`,
then run it now: `kubectl create job <name> --from=cronjob/report`.
