#!/usr/bin/env bash
# Deploys an API whose APP_MODE env var has a typo: the process exits at start.
set -euo pipefail
NS="${LAB_NS:-lab-crashloop-env}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: api
          image: busybox:1.36
          env:
            - name: APP_MODE
              value: prodcution
          command: ["sh", "-c"]
          args:
            - |
              case "$APP_MODE" in
                production|staging)
                  echo "api starting in $APP_MODE mode"
                  touch /tmp/ready
                  exec sleep 3600 ;;
                *)
                  echo "FATAL: unsupported APP_MODE='$APP_MODE' (expected: production or staging)"
                  exit 1 ;;
              esac
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
