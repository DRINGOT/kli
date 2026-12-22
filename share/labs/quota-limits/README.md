# No pod created: a ResourceQuota requires limits

The `worker` Deployment in namespace `lab-quota-limits` shows 0/1, and
`kubectl get pods` lists nothing at all. The platform team added quotas to
every namespace this morning.

Mission: find out why no pod is created, and fix the Deployment. The quota
must stay.

Done when: `kubectl -n lab-quota-limits get deployment worker` shows 1/1.
