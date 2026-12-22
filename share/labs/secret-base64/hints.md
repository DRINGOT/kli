Look at the value the app really gets:
`kubectl exec deploy/reports -- sh -c 'echo $DB_PASSWORD'`.
---
`data:` values are base64 and the API decodes them once. The value was
encoded twice, so the pod gets base64 text.
---
Recreate the Secret from the clear value and let kubectl encode it:
`kubectl create secret generic db --from-literal=password=s3cret
--dry-run=client -o yaml | kubectl apply -f -`, then restart the rollout.
