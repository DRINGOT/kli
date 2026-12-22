#!/usr/bin/env bash
# Loads 48 MB into tmpfs (charged to the container memory) under a 32Mi limit.
set -euo pipefail
NS="${LAB_NS:-lab-oom-killed}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache
spec:
  replicas: 1
  selector:
    matchLabels: {app: cache}
  template:
    metadata:
      labels: {app: cache}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: cache
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              echo "loading 48 MB dataset in memory"
              dd if=/dev/zero of=/dev/shm/dataset bs=1M count=48 2>/dev/null
              echo "dataset loaded"
              touch /tmp/ready
              exec sleep 3600
          resources:
            requests: {memory: 32Mi}
            limits: {memory: 32Mi}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
