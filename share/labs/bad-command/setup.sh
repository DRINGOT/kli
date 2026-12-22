#!/usr/bin/env bash
# The command is /bin/bash, which busybox does not ship.
set -euo pipefail
NS="${LAB_NS:-lab-bad-command}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: worker
spec:
  replicas: 1
  selector:
    matchLabels: {app: worker}
  template:
    metadata:
      labels: {app: worker}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: worker
          image: busybox:1.36
          command: ["/bin/bash", "-c"]
          args: ["echo worker started; touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
