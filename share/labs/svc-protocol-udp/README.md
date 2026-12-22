# Connection refused: Service port is UDP

In namespace `lab-svc-protocol-udp`, the `metrics` pods serve HTTP and the
`metrics` Service has endpoints. From the `client` pod, HTTP to the
Service fails:

    kubectl -n lab-svc-protocol-udp exec deploy/client -- wget -qO- -T 2 http://metrics

Mission: make `http://metrics` answer from the client pod.

Done when: the wget above prints `metrics`.
