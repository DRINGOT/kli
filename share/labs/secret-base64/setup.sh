#!/usr/bin/env bash
# The Secret data is base64 of base64("s3cret").
set -euo pipefail
NS="${LAB_NS:-lab-secret-base64}"
# Encoded here, not written out: a literal value looks like a leaked secret.
TWICE=$(printf '%s' s3cret | base64 | tr -d '\n' | base64 | tr -d '\n')
kubectl --context kind-kli-lab -n "$NS" apply -f - <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: db
data:
  password: ${TWICE}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reports
spec:
  replicas: 1
  selector:
    matchLabels: {app: reports}
  template:
    metadata:
      labels: {app: reports}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: reports
          image: busybox:1.36
          command: ["sh", "-c", "echo connecting as reports; exec sleep 3600"]
          env:
            - name: DB_PASSWORD
              valueFrom:
                secretKeyRef: {name: db, key: password}
          readinessProbe:
            exec: {command: ["sh", "-c", "test \"\$DB_PASSWORD\" = s3cret"]}
            periodSeconds: 2
YAML
