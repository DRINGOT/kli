# Solution

The CronJob is suspended, so it never creates a Job:

    kubectl -n lab-cronjob-suspended get cronjob report
    NAME     SCHEDULE    TIMEZONE   SUSPEND   ACTIVE   LAST SCHEDULE
    report   * * * * *   <none>     True      0        <none>

Resume it, then trigger a run now instead of waiting for the next minute:

```bash
kubectl -n lab-cronjob-suspended patch cronjob report -p '{"spec":{"suspend":false}}'
kubectl -n lab-cronjob-suspended create job report-manual --from=cronjob/report
```
