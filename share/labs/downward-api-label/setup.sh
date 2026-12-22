#!/usr/bin/env bash
# APP_VERSION comes from label "version", which the pod template lost.
set -euo pipefail
NS="${LAB_NS:-lab-downward-api-label}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: tracker
spec:
  replicas: 1
  selector:
    matchLabels: {app: tracker}
  template:
    metadata:
      labels: {app: tracker}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: tracker
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              if [ -z "$APP_VERSION" ]; then
                echo "FATAL: APP_VERSION is empty"
                exit 1
              fi
              echo "tracker $APP_VERSION"
              touch /tmp/ready
              exec sleep 3600
          env:
            - name: APP_VERSION
              valueFrom:
                fieldRef: {fieldPath: "metadata.labels['version']"}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
