Ask the API server directly, as the app: `kubectl auth can-i list pods
--as=system:serviceaccount:<namespace>:monitor`. Then try `get pods`.
---
Two things must line up: the Role must allow the verb, and the RoleBinding
must name the right subject. `kubectl describe role pod-reader` and
`kubectl describe rolebinding monitor-pod-reader`.
---
The Role only allows `get`, and the binding names `monitoring`, not
`monitor`. Add `list` and `watch` to the Role (`kubectl edit role
pod-reader`), and bind the right account: `kubectl create rolebinding
... --role=pod-reader --serviceaccount=<namespace>:monitor`.
