# CreateContainerConfigError: a ConfigMap key is missing

The `app` Deployment in namespace `lab-missing-cm-key` reads its settings
from the ConfigMap `app-config`. Its pod is stuck: the container is never
created.

Mission: find out what the kubelet is missing and make the pod start.
There is more than one valid fix.

Done when: `kubectl -n lab-missing-cm-key get deployment app` shows 1/1.
