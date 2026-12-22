Look at a Pending pod: `kubectl describe pod <pod>`. FailedScheduling
explains which rule no node satisfies.
---
`didn't match pod anti-affinity rules`: each replica refuses a node that
already runs a `cache` pod (`topologyKey: kubernetes.io/hostname`). Count
the nodes: `kubectl get nodes`.
---
Turn the rule into a preference: move the term under
`preferredDuringSchedulingIgnoredDuringExecution`, wrapped in
`{weight: 100, podAffinityTerm: ...}`. The running pod still enforces the
old rule against new pods: scale to 0 before the change, then back to 3.
