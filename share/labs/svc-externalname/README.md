# Bad address: ExternalName points to the wrong name

In namespace `lab-svc-externalname`, apps reach the payment backend
through the alias Service `payments`, of type ExternalName. From the
`client` pod:

    kubectl -n lab-svc-externalname exec deploy/client -- wget -qO- -T 2 http://payments
    wget: bad address 'payments'

Mission: make the alias work. The backend is the `payment-api` Service of
this namespace.

Done when: the wget above prints `payment-api`.
