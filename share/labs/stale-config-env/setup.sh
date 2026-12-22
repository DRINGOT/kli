#!/usr/bin/env bash
# Pods start with PAYMENT_MODE=disabled, then the ConfigMap is fixed under them.
set -euo pipefail
NS="${LAB_NS:-lab-stale-config-env}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: checkout-config
data:
  PAYMENT_MODE: disabled
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
spec:
  replicas: 2
  selector:
    matchLabels: {app: checkout}
  template:
    metadata:
      labels: {app: checkout}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: checkout
          image: busybox:1.36
          envFrom:
            - configMapRef: {name: checkout-config}
          command: ["sh", "-c", "echo PAYMENT_MODE=$PAYMENT_MODE; exec sleep 3600"]
          readinessProbe:
            exec: {command: ["sh", "-c", "test \"$PAYMENT_MODE\" = live"]}
            periodSeconds: 2
YAML
deadline=$(( $(date +%s) + 90 ))
until [[ "$(k get pods -l app=checkout --field-selector=status.phase=Running -o name | wc -l)" -ge 2 ]]; do
    (( $(date +%s) >= deadline )) && { echo "checkout pods did not start"; exit 1; }
    sleep 1
done
k patch configmap checkout-config --type=merge -p '{"data":{"PAYMENT_MODE":"live"}}'
