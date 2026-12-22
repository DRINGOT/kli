# Service down: Deployment scaled to zero

In namespace `lab-scaled-to-zero`, the `frontend` Service stopped answering
during the night. Nobody deleted anything, there is no error event, and
`kubectl get pods` lists nothing.

Mission: find out where the pods went, and bring the frontend back with
its usual 2 replicas.

Done when: `kubectl -n lab-scaled-to-zero get deployment frontend` shows 2/2.
