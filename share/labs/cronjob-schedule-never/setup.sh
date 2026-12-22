#!/usr/bin/env bash
# The schedule is February 31st: valid syntax, never due.
set -euo pipefail
NS="${LAB_NS:-lab-cronjob-schedule-never}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: cleanup
spec:
  schedule: "0 0 31 2 *"
  jobTemplate:
    metadata:
      labels: {app: cleanup}
    spec:
      backoffLimit: 1
      template:
        spec:
          restartPolicy: Never
          terminationGracePeriodSeconds: 1
          containers:
            - name: cleanup
              image: busybox:1.36
              command: ["sh", "-c", "echo removed 3 stale sessions"]
YAML
