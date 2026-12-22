# Solution

Two pods cannot bind the same port of one node:

    kubectl -n lab-hostport-conflict describe pod -l app=ingress-proxy | grep FailedScheduling
    0/1 nodes are available: 1 node(s) didn't have free ports for the requested pod ports.

```bash
kubectl -n lab-hostport-conflict patch deployment ingress-proxy --type=json -p '[{"op":"remove","path":"/spec/template/spec/containers/0/ports/0/hostPort"}]'
```
