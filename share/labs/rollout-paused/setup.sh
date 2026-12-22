#!/usr/bin/env bash
# Version 1 runs, the rollout is paused, then version 2 is applied.
set -euo pipefail
NS="${LAB_NS:-lab-rollout-paused}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: api
          image: busybox:1.36
          env:
            - {name: APP_VERSION, value: "1"}
          command: ["sh", "-c", "echo api version $APP_VERSION; touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
k rollout status deployment/api --timeout=90s
k rollout pause deployment/api
k set env deployment/api APP_VERSION=2
