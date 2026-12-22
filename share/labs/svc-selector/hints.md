A Service forwards to the pods its selector matches. `kubectl describe
service shop` shows the selector and the resulting Endpoints.
---
The Endpoints list is empty: no pod carries the labels the Service selects.
Compare with the pods: `kubectl get pods --show-labels`.
---
Make the Service selector equal to the pod labels, with `kubectl edit
service shop` or `kubectl patch service shop --type=merge -p
'{"spec":{"selector":{"app":"<label value>"}}}'`.
