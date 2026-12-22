# Quota requires limits, the Deployment cannot change

In namespace `lab-quota-needs-limitrange`, the `vendor-agent` Deployment
comes from a vendor chart: its manifest must not be edited, and it sets no
resources. Since the platform team added a ResourceQuota, it has no pod.

Mission: let the agent run without editing its spec and without removing
the quota.

Done when: `kubectl -n lab-quota-needs-limitrange get deployment vendor-agent` shows 1/1.
