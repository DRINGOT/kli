# Pending PVC: access mode not supported

In namespace `lab-pvc-accessmode`, the `media` Deployment was written for
shared network storage. Its claim `media` is Pending, and so is the pod.
The lab cluster only has the `standard` class (local-path).

Mission: get the claim provisioned and the pod running with the storage
this cluster offers.

Done when: `kubectl -n lab-pvc-accessmode get pvc media` is Bound and
`kubectl -n lab-pvc-accessmode get deployment media` shows 1/1.
