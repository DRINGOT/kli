# Fix a Deployment selector: it is immutable

In namespace `lab-selector-immutable`, the shared `payments` Service
selects `app=payments`. The `payments` Deployment was created with the
label `app=payment`, so the Service has no endpoints. The Service is used
by other teams and must not change.

Mission: make the Deployment pods carry `app=payments` (selector
included), and get `http://payments` answering from the `client` pod.

Done when: `kubectl -n lab-selector-immutable exec deploy/client -- wget
-qO- -T 2 http://payments` prints `payments`.
