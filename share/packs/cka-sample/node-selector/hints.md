The scheduler writes its reasons in the pod events: `kubectl describe pod
<pod>`, look for FailedScheduling.
---
"didn't match Pod's node affinity/selector": the pod asks for a node label.
See which one (`kubectl get deployment cache -o yaml`, `nodeSelector`) and
what the nodes have (`kubectl get nodes --show-labels`).
---
Either give a node the label (`kubectl label node <node> disktype=ssd`) or
remove the `nodeSelector` from the pod template.
