# Solution

The pod events and the Secret disagree on the key:

    kubectl -n lab-secret-env-key describe pod -l app=orders
    Error: couldn't find key password in Secret lab-secret-env-key/db-credentials
    kubectl -n lab-secret-env-key describe secret db-credentials   # db-password: 6 bytes

Point the Deployment at the existing key:

```bash
kubectl -n lab-secret-env-key patch deployment orders --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/env/0/valueFrom/secretKeyRef/key","value":"db-password"}]'
```
