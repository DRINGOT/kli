Per-pod names like `db-0.<service>` come from the `serviceName` of the
StatefulSet: `kubectl get statefulset db -o jsonpath='{.spec.serviceName}'`.
---
That Service must exist and be headless (`clusterIP: None`), with a
selector matching the pods. `kubectl get services` shows only `db`, a
normal ClusterIP Service.
---
Create the headless Service `db-headless` (selector `app: db`, port
8080, `clusterIP: None`).
