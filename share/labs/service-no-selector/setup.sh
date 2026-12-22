#!/usr/bin/env bash
# The Service has no selector, so nothing fills its endpoints.
set -euo pipefail
NS="${LAB_NS:-lab-service-no-selector}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
spec:
  replicas: 2
  selector:
    matchLabels: {app: catalog}
  template:
    metadata:
      labels: {app: catalog}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: catalog
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo catalog > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: catalog
spec:
  ports:
    - {port: 80, targetPort: 8080}
YAML
