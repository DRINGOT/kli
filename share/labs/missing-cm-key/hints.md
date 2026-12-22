The pod STATUS is CreateContainerConfigError: the container cannot even be
created, so there are no logs. `kubectl describe pod <pod>` shows the reason
in its events.
---
The event names a key that the kubelet could not find in a ConfigMap. List
the keys that really exist: `kubectl get configmap app-config -o yaml`.
---
The Deployment asks for `DB_HOST`, the ConfigMap has `DATABASE_HOST`. Either
add the missing key to the ConfigMap (`kubectl patch` or `kubectl edit`), or
change the key the Deployment references.
