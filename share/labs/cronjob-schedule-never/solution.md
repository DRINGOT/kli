# Solution

The schedule is valid cron syntax, for a day that does not exist:

    kubectl -n lab-cronjob-schedule-never get cronjob cleanup
    NAME      SCHEDULE      SUSPEND   ACTIVE   LAST SCHEDULE
    cleanup   0 0 31 2 *    False     0        <none>

Fix it, then run it once now:

```bash
kubectl -n lab-cronjob-schedule-never patch cronjob cleanup -p '{"spec":{"schedule":"*/5 * * * *"}}'
kubectl -n lab-cronjob-schedule-never create job cleanup-manual --from=cronjob/cleanup
```
