# Solution

The init container says what it lacks:

    kubectl -n lab-init-crash logs deployment/app -c migrate
    FATAL: SCHEMA_VERSION is not set

```bash
kubectl -n lab-init-crash set env deployment/app -c migrate SCHEMA_VERSION=12
```
