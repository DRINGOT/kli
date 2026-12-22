# Init:0/1: init container waits for a missing Service

In namespace `lab-init-wait-svc`, the `app` pod has been in `Init:0/1` for
a long time. The `postgres` database it depends on is Running.

Mission: find out what the init container waits for, and let the app start
without changing the `app` Deployment.

Done when: `kubectl -n lab-init-wait-svc get deployment app` shows 1/1.
