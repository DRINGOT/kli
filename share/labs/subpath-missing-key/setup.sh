#!/usr/bin/env bash
# subPath gateway.conf; the ConfigMap key is gateway.yaml.
set -euo pipefail
NS="${LAB_NS:-lab-subpath-missing-key}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: gateway-config
data:
  gateway.yaml: |
    routes: 12
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: gateway
spec:
  replicas: 1
  selector:
    matchLabels: {app: gateway}
  template:
    metadata:
      labels: {app: gateway}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: config
          configMap: {name: gateway-config}
      containers:
        - name: gateway
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              f=/etc/gateway/gateway.conf
              if [ ! -f "$f" ]; then
                echo "FATAL: $f is not a file"
                ls -ld "$f"
                exit 1
              fi
              cat "$f"
              touch /tmp/ready
              exec sleep 3600
          volumeMounts:
            - {name: config, mountPath: /etc/gateway/gateway.conf, subPath: gateway.conf}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
