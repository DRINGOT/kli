#!/usr/bin/env bash
# ConfigMap flags is immutable and holds NEW_CART=off.
set -euo pipefail
NS="${LAB_NS:-lab-cm-immutable}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: flags
immutable: true
data:
  NEW_CART: "off"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
spec:
  replicas: 1
  selector:
    matchLabels: {app: checkout}
  template:
    metadata:
      labels: {app: checkout}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: checkout
          image: busybox:1.36
          command: ["sh", "-c", "echo NEW_CART=$NEW_CART; exec sleep 3600"]
          envFrom:
            - configMapRef: {name: flags}
          readinessProbe:
            exec: {command: ["sh", "-c", "test \"$NEW_CART\" = on"]}
            periodSeconds: 2
YAML
