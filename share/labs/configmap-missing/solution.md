# Solution

The pod events give the cause:

    kubectl -n lab-configmap-missing describe pod -l app=notifier
    Error: configmap "notifier-config" not found

Create the ConfigMap, then restart the rollout instead of waiting for the
kubelet to retry:

```bash
kubectl -n lab-configmap-missing create configmap notifier-config --from-literal=SMTP_HOST=mail.internal --from-literal=SMTP_PORT=25
kubectl -n lab-configmap-missing rollout restart deployment/notifier
```
