#!/usr/bin/env bash
# The volume projects key app.yaml; the ConfigMap key is app.yml.
set -euo pipefail
NS="${LAB_NS:-lab-cm-volume-key}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: render-config
data:
  app.yml: |
    workers: 2
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: render
spec:
  replicas: 1
  selector:
    matchLabels: {app: render}
  template:
    metadata:
      labels: {app: render}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: config
          configMap:
            name: render-config
            items:
              - {key: app.yaml, path: settings.yaml}
      containers:
        - name: render
          image: busybox:1.36
          command: ["sh", "-c", "cat /etc/render/settings.yaml && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: config, mountPath: /etc/render}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
