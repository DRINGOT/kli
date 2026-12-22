#!/usr/bin/env bash
# The shell script calls "slep" instead of "sleep".
set -euo pipefail
NS="${LAB_NS:-lab-command-typo}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: poller
spec:
  replicas: 1
  selector:
    matchLabels: {app: poller}
  template:
    metadata:
      labels: {app: poller}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: poller
          image: busybox:1.36
          command: ["sh", "-c", "echo poller started; touch /tmp/ready; exec slep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
