#!/usr/bin/env bash
# envFrom uses prefix CFG_, so the app sees CFG_REDIS_HOST.
set -euo pipefail
NS="${LAB_NS:-lab-env-from-prefix}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: redis-config
data:
  REDIS_HOST: redis.cache.internal
  REDIS_PORT: "6379"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache-api
spec:
  replicas: 1
  selector:
    matchLabels: {app: cache-api}
  template:
    metadata:
      labels: {app: cache-api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: cache-api
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              if [ -z "$REDIS_HOST" ]; then echo "FATAL: REDIS_HOST is not set"; exit 1; fi
              echo "redis at $REDIS_HOST:$REDIS_PORT"
              touch /tmp/ready
              exec sleep 3600
          envFrom:
            - configMapRef: {name: redis-config}
              prefix: CFG_
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
