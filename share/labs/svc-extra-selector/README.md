# Service without endpoints: one selector label too many

In namespace `lab-svc-extra-selector`, the `web` pods are Running and
Ready. The `web` Service was updated to "be more precise" and has had no
endpoints since.

Mission: make the Service send traffic to the pods again. Do not change the
`web` Deployment.

Done when: the `web` Service has endpoints
(`kubectl -n lab-svc-extra-selector get endpointslices`).
