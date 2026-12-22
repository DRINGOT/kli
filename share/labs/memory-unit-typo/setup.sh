#!/usr/bin/env bash
# memory: 128m means 0.128 bytes, not 128 MiB.
set -euo pipefail
NS="${LAB_NS:-lab-memory-unit-typo}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: thumbs
spec:
  replicas: 1
  selector:
    matchLabels: {app: thumbs}
  template:
    metadata:
      labels: {app: thumbs}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: thumbs
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          resources:
            requests: {memory: 128m}
            limits: {memory: 128m}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
