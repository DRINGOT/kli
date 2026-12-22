# Frontend not Ready: backend URL uses the wrong Service name

In namespace `lab-wrong-svc-dns`, the `frontend` pod is Running but never
Ready: its readiness probe calls the backend through `BACKEND_URL`. The
`backend` pods are Ready and serve HTTP.

Mission: find out why the frontend cannot reach the backend, and fix the
frontend configuration. Do not change the backend.

Done when: `kubectl -n lab-wrong-svc-dns get deployment frontend` shows 1/1.
