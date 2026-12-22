#!/usr/bin/env bash
# The app writes to /tmp, the root filesystem is read-only and /tmp has no volume.
set -euo pipefail
NS="${LAB_NS:-lab-readonly-rootfs}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: renderer
spec:
  replicas: 1
  selector:
    matchLabels: {app: renderer}
  template:
    metadata:
      labels: {app: renderer}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: renderer
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              echo "rendering cache to /tmp/cache"
              mkdir -p /tmp/cache || exit 1
              touch /tmp/ready
              exec sleep 3600
          securityContext:
            readOnlyRootFilesystem: true
            allowPrivilegeEscalation: false
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
