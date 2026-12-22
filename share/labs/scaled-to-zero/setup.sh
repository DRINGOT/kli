#!/usr/bin/env bash
# The frontend Deployment was scaled to 0 replicas and left there.
set -euo pipefail
NS="${LAB_NS:-lab-scaled-to-zero}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  annotations:
    kubernetes.io/change-cause: "scaled down for maintenance window"
spec:
  replicas: 0
  selector:
    matchLabels: {app: frontend}
  template:
    metadata:
      labels: {app: frontend}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: frontend
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo frontend > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
          readinessProbe:
            tcpSocket: {port: 8080}
            periodSeconds: 2
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
spec:
  selector: {app: frontend}
  ports:
    - {port: 80, targetPort: 8080}
YAML
