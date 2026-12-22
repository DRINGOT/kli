#!/usr/bin/env bash
# The CronJob was left suspended after an incident.
set -euo pipefail
NS="${LAB_NS:-lab-cronjob-suspended}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: report
spec:
  schedule: "* * * * *"
  suspend: true
  successfulJobsHistoryLimit: 3
  jobTemplate:
    metadata:
      labels: {app: report}
    spec:
      backoffLimit: 1
      template:
        metadata:
          labels: {app: report}
        spec:
          restartPolicy: Never
          terminationGracePeriodSeconds: 1
          containers:
            - name: report
              image: busybox:1.36
              command: ["sh", "-c", "echo report generated at $(date)"]
YAML
