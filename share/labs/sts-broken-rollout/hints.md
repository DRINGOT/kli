`kubectl describe pod kv-0`: why is it not Ready? With the default
`OrderedReady` policy, `kv-1` waits for `kv-0` to be Ready.
---
Fix the probe in the StatefulSet. Then watch `kv-0`: a StatefulSet does
not replace a pod that never became Ready with the new template.
---
After the patch, delete `kv-0` yourself: it comes back from the new
template.
