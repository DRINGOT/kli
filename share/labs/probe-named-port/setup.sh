#!/usr/bin/env bash
# The probe uses port name "http"; the container declares its port as "web".
set -euo pipefail
NS="${LAB_NS:-lab-probe-named-port}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: quote
spec:
  replicas: 1
  selector:
    matchLabels: {app: quote}
  template:
    metadata:
      labels: {app: quote}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: quote
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo quote > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - {name: web, containerPort: 8080}
          readinessProbe:
            httpGet: {path: /, port: http}
            periodSeconds: 2
YAML
