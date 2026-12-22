#!/usr/bin/env bash
# A quota of 2 pods; the default rolling update needs a third (surge) pod.
set -euo pipefail
NS="${LAB_NS:-lab-rollout-quota-surge}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ResourceQuota
metadata:
  name: pods
spec:
  hard:
    pods: "2"
YAML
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
          command: ["sh", "-c", "touch /tmp/ready; exec sleep 3600"]
          env:
            - {name: VERSION, value: "1"}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
k rollout status deployment/api --timeout=90s
k set env deployment/api VERSION=2
