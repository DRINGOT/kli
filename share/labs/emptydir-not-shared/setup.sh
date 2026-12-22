#!/usr/bin/env bash
# Each container mounts its own emptyDir; they do not share files.
set -euo pipefail
NS="${LAB_NS:-lab-emptydir-not-shared}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: logs
          emptyDir: {}
        - name: tailer-logs
          emptyDir: {}
      containers:
        - name: app
          image: busybox:1.36
          command: ["sh", "-c", "while true; do date >> /logs/access.log; sleep 1; done"]
          volumeMounts:
            - {name: logs, mountPath: /logs}
        - name: tailer
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
          volumeMounts:
            - {name: tailer-logs, mountPath: /logs}
          readinessProbe:
            exec: {command: ["test", "-s", "/logs/access.log"]}
            periodSeconds: 2
YAML
