`kubectl describe pod <frontend pod>` shows the readiness probe error, and
the env of the container shows the URL it calls.
---
`bad address 'backend-svc'`: that DNS name does not exist. A Service is
reached by its name and its `port`, not the pod port:
`kubectl get service backend`.
---
Fix the URL: `kubectl set env deployment/frontend
BACKEND_URL=http://<service>:<port>/ping`.
