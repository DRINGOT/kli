`Init:0/1` means the init container has not finished. Its logs are not the
default ones: `kubectl logs <pod> -c wait-for-db`.
---
It waits for `db.<namespace>.svc.cluster.local`: the DNS name of a
Service called `db`. List the Services: `kubectl get services`.
---
Expose the database under the expected name:
`kubectl expose deployment postgres --name=db --port=5432`.
