# Timeouts: a hand-written EndpointSlice

In namespace `lab-svc-endpoints-manual`, the `legacy-db` Service was
created during a migration to point at a database outside the cluster.
The database now runs here as the `db` Deployment, yet from the `client`
pod `http://legacy-db` times out (sometimes always, sometimes not).

Mission: make `legacy-db` route to the `db` pods, and only to them.

Done when: `kubectl -n lab-svc-endpoints-manual exec deploy/client -- wget
-qO- -T 2 http://legacy-db` prints `db`, every time.
