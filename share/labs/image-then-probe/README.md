# ImagePullBackOff, then a second fault

The `invoice` Deployment in namespace `lab-image-then-probe` never became
Ready after its last release. The first look says ImagePullBackOff, but
the release had more than one mistake.

Mission: get the pod Ready. The intended image is `busybox:1.36`. Keep a
readiness probe.

Done when: `kubectl -n lab-image-then-probe get deployment invoice` shows 1/1.
