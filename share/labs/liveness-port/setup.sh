#!/usr/bin/env bash
# httpd listens on 8080, the liveness probe checks port 80.
set -euo pipefail
NS="${LAB_NS:-lab-liveness-port}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: web
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo ok > /www/index.html && echo 'listening on :8080' && exec httpd -f -p 8080 -h /www"]
          ports:
            - {name: http, containerPort: 8080}
          readinessProbe:
            httpGet: {path: /, port: 8080}
            periodSeconds: 2
          livenessProbe:
            httpGet: {path: /, port: 80}
            periodSeconds: 2
            failureThreshold: 2
YAML
