`kubectl get cronjob cleanup`: SUSPEND is False, LAST SCHEDULE is
`<none>`. Read the SCHEDULE column field by field.
---
`0 0 31 2 *` is midnight on February 31st. The syntax is valid, the date
never comes.
---
`kubectl patch cronjob cleanup -p '{"spec":{"schedule":"*/5 * * * *"}}'`,
then `kubectl create job <name> --from=cronjob/cleanup`.
