# ContainerCreating: ConfigMap item key does not exist

The `render` Deployment in namespace `lab-cm-volume-key` mounts one file
from the ConfigMap `render-config` with `items`. Its pod is stuck in
ContainerCreating.

Mission: make the pod start with `/etc/render/settings.yaml` in place.
Do not change the ConfigMap.

Done when: `kubectl -n lab-cm-volume-key get deployment render` shows 1/1.
