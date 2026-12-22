#!/usr/bin/env bash
# automountServiceAccountToken: false on the pod; the app needs the token.
set -euo pipefail
NS="${LAB_NS:-lab-automount-token}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: operator
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: operator
spec:
  replicas: 1
  selector:
    matchLabels: {app: operator}
  template:
    metadata:
      labels: {app: operator}
    spec:
      terminationGracePeriodSeconds: 1
      serviceAccountName: operator
      automountServiceAccountToken: false
      containers:
        - name: operator
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              t=/var/run/secrets/kubernetes.io/serviceaccount/token
              if [ ! -s "$t" ]; then
                echo "FATAL: no token at $t"
                exit 1
              fi
              echo "token found"
              touch /tmp/ready
              exec sleep 3600
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
