#!/usr/bin/env bash
# imagePullPolicy Never with a tag that the node does not have.
set -euo pipefail
NS="${LAB_NS:-lab-image-pull-never}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: api
          image: busybox:1.37
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          imagePullPolicy: Never
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
