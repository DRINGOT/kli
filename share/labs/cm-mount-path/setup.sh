#!/usr/bin/env bash
# The app reads /etc/proxy/proxy.conf; the ConfigMap is mounted at /config.
set -euo pipefail
NS="${LAB_NS:-lab-cm-mount-path}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: proxy-config
data:
  proxy.conf: |
    listen 8080
    upstream http://backend
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: proxy
spec:
  replicas: 1
  selector:
    matchLabels: {app: proxy}
  template:
    metadata:
      labels: {app: proxy}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: proxy
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              if [ ! -f /etc/proxy/proxy.conf ]; then
                echo "FATAL: config file /etc/proxy/proxy.conf not found"
                exit 1
              fi
              echo "loaded /etc/proxy/proxy.conf"
              touch /tmp/ready
              exec sleep 3600
          volumeMounts:
            - {name: config, mountPath: /config}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
      volumes:
        - name: config
          configMap: {name: proxy-config}
YAML
