#!/usr/bin/env bash
# kv-0 has a bad readiness probe; OrderedReady blocks kv-1.
set -euo pipefail
NS="${LAB_NS:-lab-sts-broken-rollout}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: kv
spec:
  replicas: 2
  serviceName: kv
  selector:
    matchLabels: {app: kv}
  template:
    metadata:
      labels: {app: kv}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: kv
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["cat", "/tmp/healthy"]}
            periodSeconds: 2
YAML
