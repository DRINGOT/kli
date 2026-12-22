`kubectl describe pvc data-queue-0`: why is it not provisioned?
---
The claim comes from `volumeClaimTemplates`, with a class this cluster
lacks (`kubectl get storageclass`). Most of a StatefulSet spec, its claim
templates included, cannot be updated.
---
Delete the StatefulSet and the Pending claim, then apply the StatefulSet
again with `storageClassName: standard`.
