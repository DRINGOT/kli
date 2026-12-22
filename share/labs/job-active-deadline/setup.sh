#!/usr/bin/env bash
# activeDeadlineSeconds is 3, the work takes 8 seconds.
set -euo pipefail
NS="${LAB_NS:-lab-job-active-deadline}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: reindex
spec:
  activeDeadlineSeconds: 3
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
