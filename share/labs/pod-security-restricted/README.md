# No pod created: Pod Security "restricted"

The namespace `lab-pod-security-restricted` now enforces the `restricted`
Pod Security Standard. The `ledger` Deployment applied fine but has no
pod.

Mission: make the Deployment compliant. The namespace label must stay.

Done when: `kubectl -n lab-pod-security-restricted get deployment ledger` shows 1/1.
