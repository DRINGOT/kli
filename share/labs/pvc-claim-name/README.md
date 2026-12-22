# Pending pod: the volume claim name is wrong

In namespace `lab-pvc-claim-name`, the `uploads` pod is Pending. The
volume claim was created by the storage team and is ready to use.

Mission: find out why the pod cannot get its volume, and fix the
Deployment. Do not create another claim.

Done when: `kubectl -n lab-pvc-claim-name get deployment uploads` shows 1/1.
