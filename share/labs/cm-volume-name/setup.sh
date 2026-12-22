#!/usr/bin/env bash
# The volume references ConfigMap nginx-config; the real one is nginx-conf.
set -euo pipefail
NS="${LAB_NS:-lab-cm-volume-name}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: nginx-conf
data:
  default.conf: "listen 8080;"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: edge
spec:
  replicas: 1
  selector:
    matchLabels: {app: edge}
  template:
    metadata:
      labels: {app: edge}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: conf
          configMap: {name: nginx-config}
      containers:
        - name: edge
          image: busybox:1.36
          command: ["sh", "-c", "cat /etc/edge/default.conf && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: conf, mountPath: /etc/edge}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
