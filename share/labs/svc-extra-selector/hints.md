`kubectl describe service web` shows the selector. Compare with the pod
labels: `kubectl get pods --show-labels`.
---
A selector matches a pod only if every one of its labels is on the pod.
The pods have no `tier` label.
---
Remove the extra key: `kubectl patch service web --type=json -p
'[{"op":"remove","path":"/spec/selector/tier"}]'`.
