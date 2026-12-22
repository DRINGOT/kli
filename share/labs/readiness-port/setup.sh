#!/usr/bin/env bash
# httpd serves on 8080, the TCP readiness probe checks 80.
set -euo pipefail
NS="${LAB_NS:-lab-readiness-port}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: docs
spec:
  replicas: 1
  selector:
    matchLabels: {app: docs}
  template:
    metadata:
      labels: {app: docs}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: docs
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo docs > /www/index.html && echo serving on :8080 && exec httpd -f -p 8080 -h /www"]
          readinessProbe:
            tcpSocket: {port: 80}
            periodSeconds: 2
YAML
