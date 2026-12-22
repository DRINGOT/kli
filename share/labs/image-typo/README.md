# ImagePullBackOff caused by a typo in the image tag

The `web` Deployment in namespace `lab-image-typo` stays at 0/1: its pod
cannot start. The team meant to deploy the `1.36` tag of `busybox`.

Mission: find out why the pod does not start and fix the Deployment.

Done when: `kubectl -n lab-image-typo get deployment web` shows 1/1.
