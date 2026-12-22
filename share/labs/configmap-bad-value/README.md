# CrashLoopBackOff: invalid value in a ConfigMap

The `search` Deployment in namespace `lab-configmap-bad-value` reads its
log level from the ConfigMap `search-config`. After a config change this
morning, the pod crashes at start.

Mission: fix the configuration (not the Deployment) and get the pod back.

Done when: `kubectl -n lab-configmap-bad-value get deployment search` shows 1/1.
