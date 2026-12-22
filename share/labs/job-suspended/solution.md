# Solution

The Job is suspended, so the controller creates no pod:

    kubectl -n lab-job-suspended get job import -o jsonpath='{.spec.suspend}'   # true

Resume it:

```bash
kubectl -n lab-job-suspended patch job import -p '{"spec":{"suspend":false}}'
```
