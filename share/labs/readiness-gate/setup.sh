#!/usr/bin/env bash
# A readinessGate waits for a condition that no controller sets.
set -euo pipefail
NS="${LAB_NS:-lab-readiness-gate}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: edge
spec:
  replicas: 1
  selector:
    matchLabels: {app: edge}
  template:
    metadata:
      labels: {app: edge}
    spec:
      terminationGracePeriodSeconds: 1
      readinessGates:
        - conditionType: lb.example.com/registered
      containers:
        - name: edge
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
