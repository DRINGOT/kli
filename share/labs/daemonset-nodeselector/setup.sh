#!/usr/bin/env bash
# The DaemonSet only targets nodes labelled role=logging.
set -euo pipefail
NS="${LAB_NS:-lab-daemonset-nodeselector}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: log-agent
spec:
  selector:
    matchLabels: {app: log-agent}
  template:
    metadata:
      labels: {app: log-agent}
    spec:
      terminationGracePeriodSeconds: 1
      nodeSelector:
        role: logging
      containers:
        - name: log-agent
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
