# ContainerCreating: hostPath type check failed

The `spool` Deployment in namespace `lab-hostpath-type` keeps its spool on
the node, in a new directory `/tmp/kli-lab-spool-<timestamp>`. On a fresh
node the pod is stuck in ContainerCreating.

Mission: let the pod start, and have the directory created when it is
missing. Keep the hostPath volume.

Done when: `kubectl -n lab-hostpath-type get deployment spool` shows 1/1.
