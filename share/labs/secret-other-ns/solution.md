# Solution

The Secret is not in the namespace of the pod:

    kubectl -n lab-secret-other-ns describe pod -l app=mailer   # secret "smtp-credentials" not found
    kubectl -n lab-secret-other-ns-vault get secret smtp-credentials

Copy the value into this namespace, then restart:

```bash
pw=$(kubectl -n lab-secret-other-ns-vault get secret smtp-credentials -o jsonpath='{.data.password}' | base64 -d)
kubectl -n lab-secret-other-ns create secret generic smtp-credentials --from-literal=password="$pw"
kubectl -n lab-secret-other-ns rollout restart deployment/mailer
```
