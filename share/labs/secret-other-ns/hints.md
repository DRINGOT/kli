`kubectl describe pod <pod>`: the kubelet looks for the Secret in the
namespace of the pod.
---
A pod can only reference Secrets of its own namespace. The Secret must be
copied: `kubectl -n lab-secret-other-ns-vault get secret smtp-credentials`.
---
Read the value from the vault namespace and create the same Secret here
(`kubectl create secret generic smtp-credentials --from-literal=...`),
then `kubectl rollout restart deployment/mailer`.
