# ContainerCreating: ConfigMap volume name typo

The `nginx-conf` ConfigMap exists in namespace `lab-cm-volume-name`, yet
the `edge` pod that mounts it is stuck in ContainerCreating.

Mission: fix the Deployment so the pod mounts the existing ConfigMap.

Done when: `kubectl -n lab-cm-volume-name get deployment edge` shows 1/1.
