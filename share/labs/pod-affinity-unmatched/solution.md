# Solution

The affinity term selects a label that no pod has:

    kubectl -n lab-pod-affinity-unmatched describe pod -l app=api   # didn't match pod affinity rules
    kubectl -n lab-pod-affinity-unmatched get pods --show-labels    # redis pod: app=redis

```bash
kubectl -n lab-pod-affinity-unmatched patch deployment api --type=json -p '[{"op":"replace","path":"/spec/template/spec/affinity/podAffinity/requiredDuringSchedulingIgnoredDuringExecution/0/labelSelector/matchLabels/app","value":"redis"}]'
```
