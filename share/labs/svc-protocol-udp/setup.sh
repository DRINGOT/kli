#!/usr/bin/env bash
# The Service port is declared with protocol UDP; HTTP needs TCP.
set -euo pipefail
NS="${LAB_NS:-lab-svc-protocol-udp}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: metrics
spec:
  replicas: 1
  selector:
    matchLabels: {app: metrics}
  template:
    metadata:
      labels: {app: metrics}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: metrics
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo metrics > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: metrics
spec:
  selector: {app: metrics}
  ports:
    - {port: 80, targetPort: 8080, protocol: UDP}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: client
spec:
  replicas: 1
  selector:
    matchLabels: {app: client}
  template:
    metadata:
      labels: {app: client}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: client
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
YAML
