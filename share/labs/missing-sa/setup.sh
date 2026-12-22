#!/usr/bin/env bash
# The Deployment runs as ServiceAccount builder, which was never created.
set -euo pipefail
NS="${LAB_NS:-lab-missing-sa}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: builder
spec:
  replicas: 1
  selector:
    matchLabels: {app: builder}
  template:
    metadata:
      labels: {app: builder}
    spec:
      serviceAccountName: builder
      terminationGracePeriodSeconds: 1
      containers:
        - name: builder
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
