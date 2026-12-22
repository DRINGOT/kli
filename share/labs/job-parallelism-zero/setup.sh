#!/usr/bin/env bash
# parallelism: 0 means the Job runs no pod at a time.
set -euo pipefail
NS="${LAB_NS:-lab-job-parallelism-zero}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: resize
spec:
  parallelism: 0
  completions: 1
  backoffLimit: 1
  template:
    spec:
      restartPolicy: Never
      terminationGracePeriodSeconds: 1
      containers:
        - name: resize
          image: busybox:1.36
          command: ["sh", "-c", "echo resized 12 images"]
YAML
