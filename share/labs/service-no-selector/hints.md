`kubectl describe service catalog`: look at the Selector line.
---
`Selector: <none>`: the control plane only manages endpoints for Services
with a selector. Find the pod labels: `kubectl get pods --show-labels`.
---
`kubectl set selector service catalog 'app=catalog'`.
