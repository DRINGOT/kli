#!/usr/bin/env bash
# httpd binds 127.0.0.1:8080; the probe runs inside the pod, so it passes.
set -euo pipefail
NS="${LAB_NS:-lab-localhost-bind}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: api
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo api > /www/index.html && exec httpd -f -p 127.0.0.1:8080 -h /www"]
          ports:
            - containerPort: 8080
          readinessProbe:
            exec: {command: ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/"]}
            periodSeconds: 2
---
apiVersion: v1
kind: Service
metadata:
  name: api
spec:
  selector: {app: api}
  ports:
    - {port: 80, targetPort: 8080}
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
