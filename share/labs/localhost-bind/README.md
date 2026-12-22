# Connection refused: the app listens on localhost

In namespace `lab-localhost-bind`, the `api` pods are Ready (their probe
passes), the `api` Service has endpoints with the right port. From the
`client` pod:

    kubectl -n lab-localhost-bind exec deploy/client -- wget -qO- -T 2 http://api
    wget: can't connect to remote host: Connection refused

Mission: make `http://api` answer from the client pod. Do not change the
Service.

Done when: the wget above prints `api`.
