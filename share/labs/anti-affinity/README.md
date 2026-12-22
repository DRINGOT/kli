# Pending replicas: required pod anti-affinity

The `cache` Deployment in namespace `lab-anti-affinity` asks for 3
replicas. One is Running, the other two stay Pending. The manifest comes
from a production cluster with many nodes; the lab cluster has one.

Mission: get all 3 replicas running on this cluster, while still spreading
them across nodes whenever the cluster allows it.

Done when: `kubectl -n lab-anti-affinity get deployment cache` shows 3/3.
