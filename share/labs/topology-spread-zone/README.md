# Pending pods: spread over a zone label nodes lack

The `frontend` Deployment in namespace `lab-topology-spread-zone` spreads
its pods across availability zones. On the lab cluster all its pods stay
Pending, although the node has room.

Mission: keep a topology spread constraint, and get the 2 replicas
running on this cluster.

Done when: `kubectl -n lab-topology-spread-zone get deployment frontend` shows 2/2.
