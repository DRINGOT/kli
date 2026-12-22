Compare what the ConfigMap says with what a pod sees:
`kubectl get configmap checkout-config -o yaml` and
`kubectl exec <pod> -- env | grep PAYMENT`.
---
Environment variables are copied into the container when it starts. A
later change to the ConfigMap does not reach running containers (mounted
files do update, env does not).
---
Recreate the pods without changing the spec: `kubectl rollout restart
deployment/checkout`.
