# Solution

The Job may run zero pods at a time:

    kubectl -n lab-job-parallelism-zero get job resize -o jsonpath='{.spec.parallelism}'   # 0

```bash
kubectl -n lab-job-parallelism-zero patch job resize -p '{"spec":{"parallelism":1}}'
```
