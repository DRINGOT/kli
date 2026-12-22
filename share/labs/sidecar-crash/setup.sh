#!/usr/bin/env bash
# The log-shipper sidecar exits because SHIP_TO is not set.
set -euo pipefail
NS="${LAB_NS:-lab-sidecar-crash}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
spec:
  replicas: 1
  selector:
    matchLabels: {app: shop}
  template:
    metadata:
      labels: {app: shop}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: shop
          image: busybox:1.36
          command: ["sh", "-c", "echo shop up; exec sleep 3600"]
        - name: log-shipper
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              if [ -z "$SHIP_TO" ]; then echo "FATAL: SHIP_TO is not set"; exit 1; fi
              echo "shipping logs to $SHIP_TO"
              touch /tmp/shipping
              exec sleep 3600
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/shipping"]}
            periodSeconds: 2
YAML
