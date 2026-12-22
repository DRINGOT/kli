#!/usr/bin/env bash
# LOG_LEVEL is "verbose", which the app rejects.
set -euo pipefail
NS="${LAB_NS:-lab-configmap-bad-value}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: search-config
data:
  LOG_LEVEL: verbose
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: search
spec:
  replicas: 1
  selector:
    matchLabels: {app: search}
  template:
    metadata:
      labels: {app: search}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: search
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              case "$LOG_LEVEL" in
                debug|info|warn|error) echo "log level $LOG_LEVEL" ;;
                *) echo "FATAL: LOG_LEVEL='$LOG_LEVEL' (expected: debug, info, warn, error)"; exit 1 ;;
              esac
              touch /tmp/ready
              exec sleep 3600
          envFrom:
            - configMapRef: {name: search-config}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
