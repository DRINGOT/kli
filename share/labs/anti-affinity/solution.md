# Solution

The scheduler explains why two replicas wait:

    kubectl -n lab-anti-affinity describe pod -l app=cache | grep FailedScheduling
    0/1 nodes are available: 1 node(s) didn't match pod anti-affinity rules.

A required anti-affinity on `kubernetes.io/hostname` allows one replica per
node, and this cluster has one node. Keep the spreading, as a preference.
The running pod also carries the required rule, and it would refuse any new
pod next to it: scale to 0 first, so the rolling update does not deadlock.

```bash
kubectl -n lab-anti-affinity scale deployment/cache --replicas=0
kubectl -n lab-anti-affinity patch deployment cache --type=json -p '[{"op":"replace","path":"/spec/template/spec/affinity/podAntiAffinity","value":{"preferredDuringSchedulingIgnoredDuringExecution":[{"weight":100,"podAffinityTerm":{"labelSelector":{"matchLabels":{"app":"cache"}},"topologyKey":"kubernetes.io/hostname"}}]}}]'
kubectl -n lab-anti-affinity scale deployment/cache --replicas=3
```
