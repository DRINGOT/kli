#!/usr/bin/env bash
# envFrom references ConfigMap notifier-config, which was never created.
set -euo pipefail
NS="${LAB_NS:-lab-configmap-missing}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: notifier
spec:
  replicas: 1
  selector:
    matchLabels: {app: notifier}
  template:
    metadata:
      labels: {app: notifier}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: notifier
          image: busybox:1.36
          command: ["sh", "-c", "echo smtp is $SMTP_HOST:$SMTP_PORT; touch /tmp/ready; exec sleep 3600"]
          envFrom:
            - configMapRef: {name: notifier-config}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
