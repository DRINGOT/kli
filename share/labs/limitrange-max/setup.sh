#!/usr/bin/env bash
# A LimitRange caps containers at 256Mi; the Deployment asks for a 1Gi limit.
set -euo pipefail
NS="${LAB_NS:-lab-limitrange-max}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: LimitRange
metadata:
  name: container-limits
spec:
  limits:
    - type: Container
      max: {memory: 256Mi, cpu: 500m}
      default: {memory: 128Mi, cpu: 200m}
      defaultRequest: {memory: 64Mi, cpu: 50m}
YAML
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: report
spec:
  replicas: 1
  selector:
    matchLabels: {app: report}
  template:
    metadata:
      labels: {app: report}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: report
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          resources:
            requests: {memory: 128Mi, cpu: 100m}
            limits: {memory: 1Gi, cpu: 200m}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
