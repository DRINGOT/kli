# NodePort unreachable: wrong nodePort

In namespace `lab-nodeport-mismatch`, an external load balancer sends
traffic to port 30080 of the nodes for the `web` app. The `client` pod
plays the load balancer:

    kubectl -n lab-nodeport-mismatch exec deploy/client -- sh -c 'wget -qO- -T 2 http://$HOST_IP:30080'
    wget: can't connect to remote host: Connection refused

Mission: expose `web` on node port 30080. Do not change the client.

Done when: the wget above prints `web`.
