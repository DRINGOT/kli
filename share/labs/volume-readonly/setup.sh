#!/usr/bin/env bash
# The buffer volume is mounted with readOnly: true.
set -euo pipefail
NS="${LAB_NS:-lab-volume-readonly}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: collector
spec:
  replicas: 1
  selector:
    matchLabels: {app: collector}
  template:
    metadata:
      labels: {app: collector}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: buffer
          emptyDir: {}
      containers:
        - name: collector
          image: busybox:1.36
          command: ["sh", "-c", "echo start > /buffer/wal || exit 1; touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: buffer, mountPath: /buffer, readOnly: true}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
