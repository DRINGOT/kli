# Solution

The keys arrive renamed:

    kubectl -n lab-env-from-prefix logs deployment/cache-api --previous   # FATAL: REDIS_HOST is not set
    kubectl -n lab-env-from-prefix get deployment cache-api -o jsonpath='{.spec.template.spec.containers[0].envFrom}'
    [{"configMapRef":{"name":"redis-config"},"prefix":"CFG_"}]

```bash
kubectl -n lab-env-from-prefix patch deployment cache-api --type=json -p '[{"op":"remove","path":"/spec/template/spec/containers/0/envFrom/0/prefix"}]'
```
