# Solution

The Job was stopped by its own deadline:

    kubectl -n lab-job-active-deadline describe job reindex
    Reason: DeadlineExceeded  Message: Job was active longer than specified deadline
    kubectl -n lab-job-active-deadline get job reindex -o jsonpath='{.spec.activeDeadlineSeconds}'   # 3

Recreate it with room for the 8 seconds of work:

```bash
kubectl -n lab-job-active-deadline delete job reindex
kubectl -n lab-job-active-deadline apply -f - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: reindex
spec:
  activeDeadlineSeconds: 120
  backoffLimit: 1
  template:
    spec:
      restartPolicy: Never
      terminationGracePeriodSeconds: 1
      containers:
        - name: reindex
          image: busybox:1.36
          command: ["sh", "-c", "for i in 1 2 3 4; do echo batch $i/4; sleep 2; done; echo reindex done"]
YAML
```
