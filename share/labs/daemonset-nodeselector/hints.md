DESIRED 0 means no node is eligible. `kubectl describe daemonset
log-agent` shows the node selector.
---
No node carries `role=logging`: `kubectl get nodes --show-labels`.
---
Remove the selector: `kubectl patch daemonset log-agent --type=json -p
'[{"op":"remove","path":"/spec/template/spec/nodeSelector"}]'`.
