# Connection refused: Service targetPort is wrong

CKA domain: Services & Networking.

In namespace `lab-cka-sample-service-port`, the `web` pod is Running and
the `web` Service has endpoints. Still, from the `client` pod:

    kubectl -n lab-cka-sample-service-port exec deploy/client -- wget -qO- -T 2 http://web
    wget: can't connect to remote host: Connection refused

Mission: make `http://web` answer from the client pod, without changing
the `web` Deployment.

Done when: the wget above prints `hello`.
