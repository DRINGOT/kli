# Service without endpoints: selector mismatch

In namespace `lab-svc-selector`, the `shop` pods are Running, yet nothing
answers behind the `shop` Service: clients get "connection refused".

Mission: find out why the Service sends traffic nowhere, and fix it.

Done when: the `shop` Service has endpoints
(`kubectl -n lab-svc-selector get endpointslices`).
