# Pending PVC: the StorageClass does not exist

The `db` Deployment in namespace `lab-pvc-bad-storageclass` was copied from
the production manifests. Its pod is Pending, and so is its volume claim
`data`.

Mission: get the database running with a volume provisioned on this cluster.

Done when: `kubectl -n lab-pvc-bad-storageclass get pvc data` is Bound and
`kubectl -n lab-pvc-bad-storageclass get deployment db` shows 1/1.
