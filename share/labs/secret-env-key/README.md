# CreateContainerConfigError: wrong Secret key

The `orders` Deployment in namespace `lab-secret-env-key` reads its
database password from the Secret `db-credentials`. Its pod never starts.

Mission: find out what the kubelet cannot resolve, and fix the Deployment.
Do not change the Secret.

Done when: `kubectl -n lab-secret-env-key get deployment orders` shows 1/1.
