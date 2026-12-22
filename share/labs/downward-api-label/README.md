# CrashLoopBackOff: downward API reads a missing label

The `tracker` Deployment in namespace `lab-downward-api-label` gets its
version from a pod label, through the downward API. Its pod crashes at
start since the manifests were "cleaned up".

Mission: give the app its version (`2.4.1`) the way it expects it. Do not
change the env section.

Done when: `kubectl -n lab-downward-api-label get deployment tracker` shows 1/1.
