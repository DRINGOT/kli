# Solution

The scheduler finds no node with enough CPU:

    kubectl -n lab-cpu-request-too-high describe pod -l app=encoder
    0/1 nodes are available: 1 Insufficient cpu.
    kubectl describe node | grep -A6 Allocatable

Size the container for this cluster:

```bash
kubectl -n lab-cpu-request-too-high set resources deployment/encoder --requests=cpu=100m --limits=cpu=500m
```
