#!/usr/bin/env bash
# The container requests 64 CPUs: no node can host it.
set -euo pipefail
NS="${LAB_NS:-lab-cpu-request-too-high}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: encoder
spec:
  replicas: 1
  selector:
    matchLabels: {app: encoder}
  template:
    metadata:
      labels: {app: encoder}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: encoder
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          resources:
            requests: {cpu: "64", memory: 64Mi}
            limits: {cpu: "64", memory: 128Mi}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
