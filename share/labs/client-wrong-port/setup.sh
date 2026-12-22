#!/usr/bin/env bash
# The client calls the Service on 8080; the Service port is 80.
set -euo pipefail
NS="${LAB_NS:-lab-client-wrong-port}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 1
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
          command: ["sh", "-c", "mkdir -p /www && echo api > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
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
  name: worker
spec:
  replicas: 1
  selector:
    matchLabels: {app: worker}
  template:
    metadata:
      labels: {app: worker}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: worker
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
          env:
            - {name: API_URL, value: "http://api:8080/"}
          readinessProbe:
            exec: {command: ["sh", "-c", "wget -q -T 2 -O /dev/null \"$API_URL\""]}
            periodSeconds: 3
            timeoutSeconds: 3
YAML
