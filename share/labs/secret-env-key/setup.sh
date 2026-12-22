#!/usr/bin/env bash
# The Deployment reads key "password", the Secret holds "db-password".
set -euo pipefail
NS="${LAB_NS:-lab-secret-env-key}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: Secret
metadata:
  name: db-credentials
stringData:
  db-password: s3cret
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders
spec:
  replicas: 1
  selector:
    matchLabels: {app: orders}
  template:
    metadata:
      labels: {app: orders}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: orders
          image: busybox:1.36
          command: ["sh", "-c", "test -n \"$DB_PASSWORD\" && touch /tmp/ready; exec sleep 3600"]
          env:
            - name: DB_PASSWORD
              valueFrom:
                secretKeyRef: {name: db-credentials, key: password}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
