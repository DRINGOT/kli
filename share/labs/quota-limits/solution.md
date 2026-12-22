# Solution

The ReplicaSet events give the cause:

    kubectl -n lab-quota-limits describe replicaset -l app=worker
    Error creating: pods "worker-..." is forbidden: failed quota: compute:
    must specify limits.cpu for: worker; limits.memory for: worker; ...

The quota covers cpu and memory, the container declares neither. Set them;
the new pod template gets a fresh ReplicaSet:

```bash
kubectl -n lab-quota-limits set resources deployment/worker --requests=cpu=50m,memory=32Mi --limits=cpu=100m,memory=64Mi
```

A LimitRange with default values would also work, for every future pod.
