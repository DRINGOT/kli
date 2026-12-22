`kubectl logs <pod> --previous` names the file the app looks for.
---
The token is mounted at `/var/run/secrets/kubernetes.io/serviceaccount`
unless automounting is disabled, on the ServiceAccount or on the pod:
`kubectl get deployment operator -o yaml | grep -i automount`.
---
`kubectl patch deployment operator -p
'{"spec":{"template":{"spec":{"automountServiceAccountToken":true}}}}'`.
