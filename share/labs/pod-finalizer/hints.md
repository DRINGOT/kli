`kubectl get pod legacy-worker -o yaml`: look at `metadata` for
`deletionTimestamp` and `finalizers`.
---
A deleted object stays until its `finalizers` list is empty. The
controller that would remove `kli.example.com/drain` does not exist any
more. `--force --grace-period=0` does not help with finalizers.
---
Remove the finalizer yourself: `kubectl patch pod legacy-worker
--type=json -p '[{"op":"remove","path":"/metadata/finalizers"}]'`.
