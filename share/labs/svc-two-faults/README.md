# Connection refused: two faults in one Service

In namespace `lab-svc-two-faults`, the `store` pods serve HTTP and are
Ready. The `store` Service was written from memory. From the `client` pod:

    kubectl -n lab-svc-two-faults exec deploy/client -- wget -qO- -T 2 http://store

fails. Fixing the first thing you find may not be enough.

Mission: make `http://store` answer from the client pod. Do not change the
`store` Deployment.

Done when: the wget above prints `store`.
