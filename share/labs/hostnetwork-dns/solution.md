# Solution

On the host network, the default policy gives the pod the resolver of the
node, which knows nothing about Services:

    kubectl -n lab-hostnetwork-dns exec deploy/node-exporter -- cat /etc/resolv.conf

```bash
kubectl -n lab-hostnetwork-dns patch deployment node-exporter -p '{"spec":{"template":{"spec":{"dnsPolicy":"ClusterFirstWithHostNet"}}}}'
```
