#!/usr/bin/env bash
# The namespace enforces restricted; the Deployment sets no securityContext.
set -euo pipefail
NS="${LAB_NS:-lab-pod-security-restricted}"
kubectl --context kind-kli-lab label namespace "$NS" pod-security.kubernetes.io/enforce=restricted --overwrite
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
spec:
  replicas: 1
  selector:
    matchLabels: {app: ledger}
  template:
    metadata:
      labels: {app: ledger}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: ledger
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
