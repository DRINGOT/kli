#!/usr/bin/env bash
# The inventory Service lives in another namespace; the short name only resolves locally.
set -euo pipefail
NS="${LAB_NS:-lab-cross-ns-dns}"
INV="$NS-inventory"
kubectl --context kind-kli-lab create namespace "$INV" --dry-run=client -o yaml | kubectl --context kind-kli-lab apply -f -
kubectl --context kind-kli-lab -n "$INV" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
spec:
  replicas: 1
  selector:
    matchLabels: {app: inventory}
  template:
    metadata:
      labels: {app: inventory}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: inventory
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo 42 > /www/stock && exec httpd -f -p 8080 -h /www"]
          ports:
            - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: inventory
spec:
  selector: {app: inventory}
  ports:
    - {port: 80, targetPort: 8080}
YAML
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
spec:
  replicas: 1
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
          command: ["sh", "-c", "echo inventory is $INVENTORY_URL; exec sleep 3600"]
          env:
            - {name: INVENTORY_URL, value: "http://inventory/stock"}
          readinessProbe:
            exec: {command: ["sh", "-c", "wget -q -T 2 -O /dev/null \"$INVENTORY_URL\""]}
            periodSeconds: 3
            timeoutSeconds: 3
YAML
