# ErrImageNeverPull: image not on the node

The `api` Deployment in namespace `lab-image-pull-never` was moved to an
air-gapped setup: images are never pulled, only taken from the node. Its
pod does not start.

Mission: find out why, and run the app with an image that the node already
has (`busybox:1.36`). Keep `imagePullPolicy: Never`.

Done when: `kubectl -n lab-image-pull-never get deployment api` shows 1/1.
