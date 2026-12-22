# CrashLoopBackOff: ConfigMap mounted at the wrong path

The `proxy` Deployment in namespace `lab-cm-mount-path` reads its settings
from the ConfigMap `proxy-config`. The ConfigMap is correct, yet the pod
crashes at start.

Mission: find out where the app looks for its file and where the file
really is, and fix the Deployment.

Done when: `kubectl -n lab-cm-mount-path get deployment proxy` shows 1/1.
