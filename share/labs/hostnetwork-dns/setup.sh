#!/usr/bin/env bash
# hostNetwork with the default dnsPolicy falls back to the node resolver.
set -euo pipefail
NS="${LAB_NS:-lab-hostnetwork-dns}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: collector
spec:
  replicas: 1
  selector:
    matchLabels: {app: collector}
  template:
    metadata:
      labels: {app: collector}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: collector
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo collector > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: collector
spec:
  selector: {app: collector}
  ports:
    - {port: 80, targetPort: 8080}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: node-exporter
spec:
  replicas: 1
  selector:
    matchLabels: {app: node-exporter}
  template:
    metadata:
      labels: {app: node-exporter}
    spec:
      terminationGracePeriodSeconds: 1
      hostNetwork: true
      containers:
        - name: node-exporter
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
          readinessProbe:
            exec: {command: ["wget", "-q", "-T", "2", "-O", "/dev/null", "http://collector/"]}
            periodSeconds: 3
            timeoutSeconds: 3
YAML
