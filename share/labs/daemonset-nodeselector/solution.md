# Solution

The DaemonSet only wants nodes that do not exist here:

    kubectl -n lab-daemonset-nodeselector describe daemonset log-agent   # Node-Selector: role=logging
    kubectl get nodes -L role                                            # no node has it

Let it run on every node:

```bash
kubectl -n lab-daemonset-nodeselector patch daemonset log-agent --type=json -p '[{"op":"remove","path":"/spec/template/spec/nodeSelector"}]'
```
