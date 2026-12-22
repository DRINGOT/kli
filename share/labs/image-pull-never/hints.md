Read the STATUS column of `kubectl get pods`, then the events of the pod:
`kubectl describe pod <pod>`.
---
`ErrImageNeverPull`: with `imagePullPolicy: Never`, the kubelet only uses
images already on the node, and this tag is not there.
---
Use the tag the node has: `kubectl set image deployment/api api=busybox:1.36`.
