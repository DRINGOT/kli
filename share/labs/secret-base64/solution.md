# Solution

The pod receives the base64 text instead of the password:

    kubectl -n lab-secret-base64 exec deploy/reports -- sh -c 'echo $DB_PASSWORD'                 # czNjcmV0
    kubectl -n lab-secret-base64 get secret db -o jsonpath='{.data.password}' | base64 -d          # czNjcmV0

Let kubectl do the encoding, then restart the pods (env is read at start):

```bash
kubectl -n lab-secret-base64 create secret generic db --from-literal=password=s3cret --dry-run=client -o yaml | kubectl -n lab-secret-base64 apply -f -
kubectl -n lab-secret-base64 rollout restart deployment/reports
```
