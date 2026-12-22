#!/usr/bin/env bash
# dnsPolicy None with a nameserver outside the cluster.
set -euo pipefail
NS="${LAB_NS:-lab-dns-policy-none}"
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
          command: ["sh", "-c", "mkdir -p /www && echo backend > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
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
      dnsPolicy: None
      dnsConfig:
        nameservers: [192.0.2.53]
        searches: [corp.example]
      containers:
        - name: frontend
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
          readinessProbe:
            exec: {command: ["wget", "-q", "-T", "2", "-O", "/dev/null", "http://backend/"]}
            periodSeconds: 3
            timeoutSeconds: 3
YAML
