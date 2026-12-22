`kubectl logs <pod> --previous` says what is missing.
---
The variable is set from `fieldRef: metadata.labels['version']` (see
`kubectl get deployment tracker -o yaml`). Compare with the labels of the
pod: `kubectl get pods --show-labels`.
---
Add the label to the pod template: `kubectl patch deployment tracker -p
'{"spec":{"template":{"metadata":{"labels":{"version":"2.4.1"}}}}}'`.
