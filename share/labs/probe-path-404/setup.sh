#!/usr/bin/env bash
# The HTTP probe asks for /healthz, which the app does not serve.
set -euo pipefail
NS="${LAB_NS:-lab-probe-path-404}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: site
spec:
  replicas: 1
  selector:
    matchLabels: {app: site}
  template:
    metadata:
      labels: {app: site}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: site
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo site > /www/index.html && exec httpd -f -p 8080 -h /www"]
          readinessProbe:
            httpGet: {path: /healthz, port: 8080}
            periodSeconds: 2
YAML
