# Solution

The app has no token, because the pod opts out of it:

    kubectl -n lab-automount-token logs deployment/operator --previous
    FATAL: no token at /var/run/secrets/kubernetes.io/serviceaccount/token
    kubectl -n lab-automount-token get deployment operator -o jsonpath='{.spec.template.spec.automountServiceAccountToken}'   # false

```bash
kubectl -n lab-automount-token patch deployment operator -p '{"spec":{"template":{"spec":{"automountServiceAccountToken":true}}}}'
```
