#!/usr/bin/env bash
# The Job archives a misspelled path, fails twice and hits its backoffLimit.
set -euo pipefail
NS="${LAB_NS:-lab-job-backoff}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: backup
spec:
  backoffLimit: 1
  template:
    metadata:
      labels: {app: backup}
    spec:
      restartPolicy: Never
      terminationGracePeriodSeconds: 1
      containers:
        - name: backup
          image: busybox:1.36
          command: ["sh", "-c", "tar czf /tmp/backup.tgz /etc/hostnmae && echo backup done"]
YAML
