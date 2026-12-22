# StatefulSet Pending: volumeClaimTemplates class

In namespace `lab-sts-storageclass`, the `queue` StatefulSet was copied
from production. `queue-0` is Pending, and so is its claim `data-queue-0`.

Mission: run the StatefulSet on the `standard` class of this cluster.

Done when: `kubectl -n lab-sts-storageclass get statefulset queue` shows
1/1 and `data-queue-0` is Bound.
