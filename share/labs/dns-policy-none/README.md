# Bad address: custom DNS settings on the pod

In namespace `lab-dns-policy-none`, the `frontend` pod never becomes
Ready: its probe calls `http://backend`, and the name does not resolve.
The `backend` Service is fine; other pods of the namespace reach it.

Mission: give the frontend the normal cluster DNS.

Done when: `kubectl -n lab-dns-policy-none get deployment frontend` shows 1/1.
