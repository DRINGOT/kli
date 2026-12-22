# Solution

The pod events give the cause:

    kubectl -n lab-missing-cm-key describe pod -l app=app
    Error: couldn't find key DB_HOST in ConfigMap lab-missing-cm-key/app-config

The ConfigMap has `DATABASE_HOST`, the Deployment reads `DB_HOST`. Add the
key the Deployment expects, then restart the rollout so that you do not
have to wait for the kubelet to retry:

```bash
kubectl -n lab-missing-cm-key patch configmap app-config --type=merge -p '{"data":{"DB_HOST":"db.internal"}}'
kubectl -n lab-missing-cm-key rollout restart deployment/app
```

The other valid fix is to point the Deployment at the existing key
(`kubectl edit deployment app`, `configMapKeyRef.key: DATABASE_HOST`).
