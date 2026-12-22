# Pod never Ready: a readiness gate nobody sets

In namespace `lab-readiness-gate`, the `edge` pod is Running, its
containers are all ready, its probe passes. Yet the pod is not Ready.
The load-balancer controller of the old cluster is not installed here,
and the team agrees its gate is no longer needed.

Mission: make the pod Ready.

Done when: `kubectl -n lab-readiness-gate get deployment edge` shows 1/1.
