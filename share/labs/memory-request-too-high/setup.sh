#!/usr/bin/env bash
# The container requests 512Gi of memory.
set -euo pipefail
NS="${LAB_NS:-lab-memory-request-too-high}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: analytics
spec:
  replicas: 1
  selector:
    matchLabels: {app: analytics}
  template:
    metadata:
      labels: {app: analytics}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: analytics
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          resources:
            requests: {memory: 512Gi}
            limits: {memory: 512Gi}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
