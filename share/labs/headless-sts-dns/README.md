# Bad address: a StatefulSet without its headless Service

In namespace `lab-headless-sts-dns`, clients reach the first replica of
the `db` StatefulSet by its stable name, `db-0.db-headless`. From the
`client` pod:

    kubectl -n lab-headless-sts-dns exec deploy/client -- wget -qO- -T 2 http://db-0.db-headless:8080
    wget: bad address 'db-0.db-headless:8080'

Mission: make the per-pod DNS name work. Do not change the StatefulSet.

Done when: the wget above prints `db`.
