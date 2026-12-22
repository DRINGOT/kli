#!/usr/bin/env bash
# The app needs 12 s to start; liveness kills it after about 6 s.
set -euo pipefail
NS="${LAB_NS:-lab-slow-start-liveness}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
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
          command: ["sh", "-c", "echo loading index for 12s; sleep 12; mkdir -p /www && echo search > /www/index.html && exec httpd -f -p 8080 -h /www"]
          readinessProbe:
            httpGet: {path: /, port: 8080}
            periodSeconds: 2
          livenessProbe:
            httpGet: {path: /, port: 8080}
            initialDelaySeconds: 2
            periodSeconds: 2
            failureThreshold: 2
YAML
