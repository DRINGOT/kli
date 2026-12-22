# Connection refused: named targetPort mismatch

In namespace `lab-svc-port-name`, the `api` pods are Running and Ready, and
the `api` Service selects them. Still, from the `client` pod:

    kubectl -n lab-svc-port-name exec deploy/client -- wget -qO- -T 2 http://api
    wget: can't connect to remote host: Connection refused

Mission: make `http://api` answer from the client pod. Do not change the
`api` Deployment.

Done when: the wget above prints `api`.
