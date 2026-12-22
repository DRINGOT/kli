#!/usr/bin/env bash
# A bare pod with the default restartPolicy Always runs a one-shot task.
set -euo pipefail
NS="${LAB_NS:-lab-pod-restart-always}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: migrate
spec:
  terminationGracePeriodSeconds: 1
  containers:
    - name: migrate
      image: busybox:1.36
      command: ["sh", "-c", "echo applying migration 42; echo migration done"]
YAML
