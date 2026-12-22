# DaemonSet with zero pods: nodeSelector

In namespace `lab-daemonset-nodeselector`, the `log-agent` DaemonSet must
run one pod on every node. `kubectl get daemonset` shows DESIRED 0.

Mission: make the DaemonSet run on the nodes of this cluster. Do not label
the nodes.

Done when: `kubectl -n lab-daemonset-nodeselector get daemonset log-agent`
shows as many READY pods as nodes.
