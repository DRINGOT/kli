# Solution

The logs of the last run give the cause:

    kubectl -n lab-env-missing logs deployment/billing --previous
    FATAL: DATABASE_URL is not set

Set the variable; the Deployment rolls out a new pod:

```bash
kubectl -n lab-env-missing set env deployment/billing DATABASE_URL=postgres://postgres.db.internal:5432/billing
```
