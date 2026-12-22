#!/usr/bin/env bash
# The Job is created suspended.
set -euo pipefail
NS="${LAB_NS:-lab-job-suspended}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: import
spec:
  suspend: true
  backoffLimit: 1
  template:
    spec:
      restartPolicy: Never
      terminationGracePeriodSeconds: 1
      containers:
        - name: import
          image: busybox:1.36
          command: ["sh", "-c", "echo imported 42 rows"]
YAML
