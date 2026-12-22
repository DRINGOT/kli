# Pending pod: the toleration does not match

The node of the lab cluster is reserved for batch work with the taint
`kli-lab/dedicated=batch:NoSchedule`. The `etl` Deployment in namespace
`lab-toleration-value` has a toleration for it, and its pod is still
Pending.

Mission: get the pod scheduled. The taint must stay.

Done when: `kubectl -n lab-toleration-value get deployment etl` shows 1/1.
