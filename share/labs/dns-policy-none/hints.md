Compare `/etc/resolv.conf` of the frontend with the one of another pod:
`kubectl exec deploy/frontend -- cat /etc/resolv.conf`.
---
`dnsPolicy: None` ignores the cluster DNS and uses only `dnsConfig`. See
both fields in `kubectl get deployment frontend -o yaml`.
---
Set `dnsPolicy: ClusterFirst` and remove `dnsConfig` (one JSON patch with
two operations).
