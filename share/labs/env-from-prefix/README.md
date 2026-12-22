# CrashLoopBackOff: envFrom adds a prefix

The `cache-api` Deployment in namespace `lab-env-from-prefix` loads every
key of the ConfigMap `redis-config` as environment variables. The app says
`REDIS_HOST` is not set, although the ConfigMap has it.

Mission: make the variables reach the app under their own names.

Done when: `kubectl -n lab-env-from-prefix get deployment cache-api` shows 1/1.
