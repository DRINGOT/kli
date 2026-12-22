#!/usr/bin/env bash
# The app requires DATABASE_URL, which the Deployment does not set.
set -euo pipefail
NS="${LAB_NS:-lab-env-missing}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
spec:
  replicas: 1
  selector:
    matchLabels: {app: billing}
  template:
    metadata:
      labels: {app: billing}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: billing
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              if [ -z "$DATABASE_URL" ]; then
                echo "FATAL: DATABASE_URL is not set"
                exit 1
              fi
              echo "connecting to $DATABASE_URL"
              touch /tmp/ready
              exec sleep 3600
          env:
            - {name: LOG_LEVEL, value: info}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
