# Pending replica: hostPort already taken

The `ingress-proxy` Deployment in namespace `lab-hostport-conflict` asks
for 2 replicas. One runs, the other stays Pending, and the cluster has
plenty of CPU and memory.

Mission: get both replicas running on this one-node cluster. Clients use
a Service, not the node port.

Done when: `kubectl -n lab-hostport-conflict get deployment ingress-proxy` shows 2/2.
