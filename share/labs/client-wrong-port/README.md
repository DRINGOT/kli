# Timeout: the client uses the pod port

In namespace `lab-client-wrong-port`, the `worker` pod never becomes Ready:
its probe calls `API_URL`, `http://api:8080/`. The `api` pods listen on
8080 and the `api` Service works for other clients.

Mission: fix the worker configuration. Do not change the Service.

Done when: `kubectl -n lab-client-wrong-port get deployment worker` shows 1/1.
