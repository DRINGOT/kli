#!/usr/bin/env bash
# Revision 1 is healthy; revision 2 points to an image that cannot be pulled.
set -euo pipefail
NS="${LAB_NS:-lab-rollout-undo}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 2
  progressDeadlineSeconds: 30
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: web
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
k rollout status deployment/web --timeout=90s
k annotate deployment/web kubernetes.io/change-cause="release 1" --overwrite
k set image deployment/web web=registry.invalid/web:2.0
k annotate deployment/web kubernetes.io/change-cause="release 2" --overwrite
