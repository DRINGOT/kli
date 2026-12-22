#!/usr/bin/env bash
# The ExternalName targets payments-api, the real Service is payment-api.
set -euo pipefail
NS="${LAB_NS:-lab-svc-externalname}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<YAML
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-api
spec:
  replicas: 1
  selector:
    matchLabels: {app: payment-api}
  template:
    metadata:
      labels: {app: payment-api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: payment-api
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo payment-api > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: payment-api
spec:
  selector: {app: payment-api}
  ports:
    - {port: 80, targetPort: 8080}
---
apiVersion: v1
kind: Service
metadata:
  name: payments
spec:
  type: ExternalName
  externalName: payments-api.$NS.svc.cluster.local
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
