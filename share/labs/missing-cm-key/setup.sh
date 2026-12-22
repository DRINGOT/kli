#!/usr/bin/env bash
# The Deployment reads key DB_HOST from a ConfigMap that only has DATABASE_HOST.
set -euo pipefail
NS="${LAB_NS:-lab-missing-cm-key}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  DATABASE_HOST: db.internal
  LOG_LEVEL: info
---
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
      containers:
        - name: app
          image: busybox:1.36
          env:
            - name: DB_HOST
              valueFrom:
                configMapKeyRef: {name: app-config, key: DB_HOST}
            - name: LOG_LEVEL
              valueFrom:
                configMapKeyRef: {name: app-config, key: LOG_LEVEL}
          command: ["sh", "-c", "echo connecting to $DB_HOST; touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
