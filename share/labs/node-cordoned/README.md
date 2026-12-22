# Pending pod: the node is cordoned

The `ledger` Deployment in namespace `lab-node-cordoned` was rolled out
right after a cluster maintenance. Its pod stays Pending.

Mission: find out why the scheduler skips the nodes, and fix the cluster.

Done when: `kubectl -n lab-node-cordoned get deployment ledger` shows 1/1.
