# Pending PVC: no static volume is big enough

In namespace `lab-pv-static-mismatch`, the `archive` app must use the pre-provisioned volume
`lab-pv-static-mismatch-archive` (class `manual`, 1Gi). Its claim
`archive` stays Pending, and so does the pod.

Mission: bind the claim to that volume. Do not change the volume.

Done when: `kubectl -n lab-pv-static-mismatch get pvc archive` is Bound to
`lab-pv-static-mismatch-archive` and the `archive` Deployment shows 1/1.
