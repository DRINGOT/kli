# Solution

The liveness probe kills the container while it is still loading:

    kubectl -n lab-slow-start-liveness logs deployment/search   # loading index for 12s
    kubectl -n lab-slow-start-liveness describe pod -l app=search   # Liveness probe failed ... will be restarted

Give the startup its own probe; liveness only begins once it succeeds:

```bash
kubectl -n lab-slow-start-liveness patch deployment search --type=json -p '[{"op":"add","path":"/spec/template/spec/containers/0/startupProbe","value":{"httpGet":{"path":"/","port":8080},"periodSeconds":2,"failureThreshold":30}}]'
```
