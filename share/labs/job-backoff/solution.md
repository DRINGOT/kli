# Solution

The Job hit its backoff limit, the logs of an attempt give the cause:

    kubectl -n lab-job-backoff describe job backup     # Reason: BackoffLimitExceeded
    kubectl -n lab-job-backoff logs -l app=backup
    tar: /etc/hostnmae: No such file or directory

The path has a typo. A Job template is immutable: replace the Job:

```bash
kubectl -n lab-job-backoff delete job backup
kubectl -n lab-job-backoff create job backup --image=busybox:1.36 -- sh -c 'tar czf /tmp/backup.tgz /etc/hostname && echo backup done'
```
