#!/usr/bin/env bash
# The init container waits for a Service named db; no Service exposes the database.
set -euo pipefail
NS="${LAB_NS:-lab-init-wait-svc}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres
spec:
  replicas: 1
  selector:
    matchLabels: {app: postgres}
  template:
    metadata:
      labels: {app: postgres}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: postgres
          image: busybox:1.36
          command: ["sh", "-c", "echo 'accepting connections on :5432'; exec sleep 3600"]
          ports:
            - containerPort: 5432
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
      initContainers:
        - name: wait-for-db
          image: busybox:1.36
          env:
            - name: NS
              valueFrom:
                fieldRef: {fieldPath: metadata.namespace}
          command: ["sh", "-c"]
          args:
            - |
              until nslookup "db.$NS.svc.cluster.local" >/dev/null 2>&1; do
                echo "waiting for service db.$NS.svc.cluster.local"
                sleep 2
              done
              echo "service db found"
      containers:
        - name: app
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
