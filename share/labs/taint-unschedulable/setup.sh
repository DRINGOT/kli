#!/usr/bin/env bash
# Taints every node NoSchedule, then deploys a workload without toleration.
set -euo pipefail
NS="${LAB_NS:-lab-taint-unschedulable}"
kubectl --context kind-kli-lab taint nodes --all kli-lab/maintenance=true:NoSchedule --overwrite
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: batch
spec:
  replicas: 1
  selector:
    matchLabels: {app: batch}
  template:
    metadata:
      labels: {app: batch}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: batch
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
