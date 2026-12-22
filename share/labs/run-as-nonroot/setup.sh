#!/usr/bin/env bash
# runAsNonRoot is set, but busybox runs as uid 0 and no runAsUser is given.
set -euo pipefail
NS="${LAB_NS:-lab-run-as-nonroot}"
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
      securityContext:
        runAsNonRoot: true
      containers:
        - name: api
          image: busybox:1.36
          command: ["sh", "-c", "echo running as uid $(id -u); touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
