# No pod created: the ServiceAccount does not exist

The `builder` Deployment in namespace `lab-missing-sa` shows 0/1, and
`kubectl get pods` lists nothing. The manifest was applied without error.

Mission: find out why no pod is created, and fix it without changing the
Deployment.

Done when: `kubectl -n lab-missing-sa get deployment builder` shows 1/1.
