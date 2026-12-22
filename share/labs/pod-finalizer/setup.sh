#!/usr/bin/env bash
# The pod carries a finalizer that no controller will ever remove.
set -euo pipefail
NS="${LAB_NS:-lab-pod-finalizer}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: legacy-worker
  finalizers: [kli.example.com/drain]
spec:
  terminationGracePeriodSeconds: 1
  containers:
    - name: worker
      image: busybox:1.36
      command: ["sh", "-c", "exec sleep 3600"]
YAML
kubectl --context kind-kli-lab -n "$NS" delete pod legacy-worker --wait=false
