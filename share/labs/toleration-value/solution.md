# Solution

The toleration does not match the taint: values are case-sensitive.

    kubectl describe nodes | grep Taints                             # kli-lab/dedicated=batch:NoSchedule
    kubectl -n lab-toleration-value get deployment etl -o jsonpath='{.spec.template.spec.tolerations}'   # value: Batch

```bash
kubectl -n lab-toleration-value patch deployment etl --type=json -p '[{"op":"replace","path":"/spec/template/spec/tolerations/0/value","value":"batch"}]'
```
