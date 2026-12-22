# CrashLoopBackOff: a required variable is not set

The `billing` Deployment in namespace `lab-env-missing` crashes at start.
The team says it "only needs to know where the database is".

Mission: find out what the app is missing, and fix the Deployment. The
database is reachable at `postgres.db.internal:5432`.

Done when: `kubectl -n lab-env-missing get deployment billing` shows 1/1.
