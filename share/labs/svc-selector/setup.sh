#!/usr/bin/env bash
# The Service selects app=shop-frontend, the pods are labelled app=shop.
set -euo pipefail
NS="${LAB_NS:-lab-svc-selector}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
spec:
  replicas: 2
  selector:
    matchLabels: {app: shop}
  template:
    metadata:
      labels: {app: shop}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: shop
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo shop > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: shop
spec:
  selector:
    app: shop-frontend
  ports:
    - port: 80
      targetPort: 8080
YAML
