#!/usr/bin/env bash
# The readiness probe looks for /tmp/healthy, the app writes /tmp/ready.
set -euo pipefail
NS="${LAB_NS:-lab-cka-sample-probe-failing}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: api
          image: busybox:1.36
          command: ["sh", "-c", "echo 'api up, ready marker: /tmp/ready'; touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["cat", "/tmp/healthy"]}
            periodSeconds: 2
YAML
