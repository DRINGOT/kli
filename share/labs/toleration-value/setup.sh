#!/usr/bin/env bash
# Taints the nodes dedicated=batch; the toleration says value Batch.
set -euo pipefail
NS="${LAB_NS:-lab-toleration-value}"
kubectl --context kind-kli-lab taint nodes --all kli-lab/dedicated=batch:NoSchedule --overwrite
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: etl
spec:
  replicas: 1
  selector:
    matchLabels: {app: etl}
  template:
    metadata:
      labels: {app: etl}
    spec:
      terminationGracePeriodSeconds: 1
      tolerations:
        - {key: kli-lab/dedicated, operator: Equal, value: Batch, effect: NoSchedule}
      containers:
        - name: etl
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
