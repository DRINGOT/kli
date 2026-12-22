#!/usr/bin/env bash
# BACKEND_URL names backend-svc:8080; the Service is backend on port 80.
set -euo pipefail
NS="${LAB_NS:-lab-wrong-svc-dns}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
spec:
  replicas: 1
  selector:
    matchLabels: {app: backend}
  template:
    metadata:
      labels: {app: backend}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: backend
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo pong > /www/ping && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
          readinessProbe:
            tcpSocket: {port: 8080}
            periodSeconds: 2
---
apiVersion: v1
kind: Service
metadata:
  name: backend
spec:
  selector: {app: backend}
  ports:
    - {port: 80, targetPort: 8080}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
spec:
  replicas: 1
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
          env:
            - name: BACKEND_URL
              value: http://backend-svc:8080/ping
          command: ["sh", "-c", "echo backend is $BACKEND_URL; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["sh", "-c", "wget -q -T 2 -O /dev/null \"$BACKEND_URL\""]}
            periodSeconds: 3
            timeoutSeconds: 3
YAML
