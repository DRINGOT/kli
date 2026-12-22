#!/usr/bin/env bash
# The postStart hook runs /opt/register.sh; the script is mounted at /opt/scripts.
set -euo pipefail
NS="${LAB_NS:-lab-poststart-hook}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: agent-scripts
data:
  register.sh: |
    echo "registered $(hostname)" > /tmp/registered
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: agent
spec:
  replicas: 1
  selector:
    matchLabels: {app: agent}
  template:
    metadata:
      labels: {app: agent}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: scripts
          configMap: {name: agent-scripts}
      containers:
        - name: agent
          image: busybox:1.36
          command: ["sh", "-c", "echo agent up; touch /tmp/ready; exec sleep 3600"]
          lifecycle:
            postStart:
              exec: {command: ["/opt/register.sh"]}
          volumeMounts:
            - {name: scripts, mountPath: /opt/scripts}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
