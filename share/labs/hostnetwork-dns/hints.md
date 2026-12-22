`kubectl exec deploy/node-exporter -- cat /etc/resolv.conf`: this is not
the cluster DNS.
---
With `hostNetwork: true`, `dnsPolicy: ClusterFirst` (the default) falls
back to the DNS settings of the node.
---
Use `dnsPolicy: ClusterFirstWithHostNet`.
