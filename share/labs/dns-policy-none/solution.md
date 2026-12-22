# Solution

The pod does not use the cluster DNS at all:

    kubectl -n lab-dns-policy-none exec deploy/frontend -- cat /etc/resolv.conf   # nameserver 192.0.2.53, search corp.example
    kubectl -n lab-dns-policy-none get deployment frontend -o jsonpath='{.spec.template.spec.dnsPolicy}'   # None

```bash
kubectl -n lab-dns-policy-none patch deployment frontend --type=json -p '[{"op":"replace","path":"/spec/template/spec/dnsPolicy","value":"ClusterFirst"},{"op":"remove","path":"/spec/template/spec/dnsConfig"}]'
```
