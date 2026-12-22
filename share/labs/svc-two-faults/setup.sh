#!/usr/bin/env bash
# The Service selects app=store-front and targets port 80; pods are app=store on 8080.
set -euo pipefail
NS="${LAB_NS:-lab-svc-two-faults}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: store
spec:
  replicas: 2
  selector:
    matchLabels: {app: store}
  template:
    metadata:
      labels: {app: store}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: store
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo store > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: store
spec:
  selector: {app: store-front}
  ports:
    - {port: 80, targetPort: 80}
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
