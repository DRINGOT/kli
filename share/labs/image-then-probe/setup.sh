#!/usr/bin/env bash
# Image tag typo, and behind it a readiness probe on the wrong file.
set -euo pipefail
NS="${LAB_NS:-lab-image-then-probe}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: invoice
spec:
  replicas: 1
  selector:
    matchLabels: {app: invoice}
  template:
    metadata:
      labels: {app: invoice}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: invoice
          image: busybox:1.63
          command: ["sh", "-c", "echo invoice up, ready marker: /tmp/ready; touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["cat", "/tmp/healthy"]}
            periodSeconds: 2
YAML
