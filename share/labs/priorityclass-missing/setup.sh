#!/usr/bin/env bash
# priorityClassName names a PriorityClass that this cluster does not have.
set -euo pipefail
NS="${LAB_NS:-lab-priorityclass-missing}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: indexer
spec:
  replicas: 1
  selector:
    matchLabels: {app: indexer}
  template:
    metadata:
      labels: {app: indexer}
    spec:
      terminationGracePeriodSeconds: 1
      priorityClassName: batch-critical
      containers:
        - name: indexer
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
