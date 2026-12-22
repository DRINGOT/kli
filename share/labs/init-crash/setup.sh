#!/usr/bin/env bash
# The migrate init container needs SCHEMA_VERSION, which is not set.
set -euo pipefail
NS="${LAB_NS:-lab-init-crash}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
spec:
  replicas: 1
  selector:
    matchLabels: {app: app}
  template:
    metadata:
      labels: {app: app}
    spec:
      terminationGracePeriodSeconds: 1
      initContainers:
        - name: migrate
          image: busybox:1.36
          command: ["sh", "-c", "if [ -z \"$SCHEMA_VERSION\" ]; then echo 'FATAL: SCHEMA_VERSION is not set'; exit 1; fi; echo migrated to $SCHEMA_VERSION"]
      containers:
        - name: app
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
