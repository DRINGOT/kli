#!/usr/bin/env bash
# The exec readiness probe runs curl, which busybox does not ship.
set -euo pipefail
NS="${LAB_NS:-lab-probe-missing-binary}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: status
spec:
  replicas: 1
  selector:
    matchLabels: {app: status}
  template:
    metadata:
      labels: {app: status}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: status
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo ok > /www/index.html && exec httpd -f -p 8080 -h /www"]
          readinessProbe:
            exec: {command: ["curl", "-sf", "http://localhost:8080/"]}
            periodSeconds: 2
YAML
