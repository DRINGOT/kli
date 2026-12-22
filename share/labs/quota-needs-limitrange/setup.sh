#!/usr/bin/env bash
# A quota on cpu/memory; the vendor Deployment declares no resources.
set -euo pipefail
NS="${LAB_NS:-lab-quota-needs-limitrange}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 512Mi
    limits.cpu: "2"
    limits.memory: 1Gi
YAML
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: vendor-agent
  annotations:
    vendor.example.com/managed: "do not edit"
spec:
  replicas: 1
  selector:
    matchLabels: {app: vendor-agent}
  template:
    metadata:
      labels: {app: vendor-agent}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: vendor-agent
          image: busybox:1.36
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
