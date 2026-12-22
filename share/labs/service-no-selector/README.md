# Service without endpoints: no selector at all

In namespace `lab-service-no-selector`, the `catalog` pods are Ready, but
the `catalog` Service has no endpoints. Its manifest was written in a
hurry.

Mission: make the Service route to the `catalog` pods.

Done when: the `catalog` Service has endpoints
(`kubectl -n lab-service-no-selector get endpointslices`).
