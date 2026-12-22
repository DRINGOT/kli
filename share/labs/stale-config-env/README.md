# ConfigMap fixed, pods unchanged: env is read at start

In namespace `lab-stale-config-env`, the `checkout` pods are not Ready
because `PAYMENT_MODE` was wrong in the ConfigMap `checkout-config`. A
colleague fixed the ConfigMap an hour ago. The pods are still not Ready.

Mission: find out why the fix did not apply, and make it apply. Do not
change the ConfigMap or the Deployment spec.

Done when: `kubectl -n lab-stale-config-env get deployment checkout` shows 2/2.
