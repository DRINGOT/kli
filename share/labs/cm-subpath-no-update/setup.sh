#!/usr/bin/env bash
# The file is mounted with subPath, which never receives ConfigMap updates.
set -euo pipefail
NS="${LAB_NS:-lab-cm-subpath-no-update}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: banner-config
data:
  feature: disabled
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: banner
spec:
  replicas: 2
  selector:
    matchLabels: {app: banner}
  template:
    metadata:
      labels: {app: banner}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: config
          configMap: {name: banner-config}
      containers:
        - name: banner
          image: busybox:1.36
          command: ["sh", "-c", "exec sleep 3600"]
          volumeMounts:
            - {name: config, mountPath: /etc/banner/feature, subPath: feature}
          readinessProbe:
            exec: {command: ["grep", "-q", "enabled", "/etc/banner/feature"]}
            periodSeconds: 2
YAML
deadline=$(( $(date +%s) + 90 ))
until [[ "$(k get pods -l app=banner --field-selector=status.phase=Running -o name | wc -l)" -ge 2 ]]; do
    (( $(date +%s) >= deadline )) && { echo "banner pods did not start"; exit 1; }
    sleep 1
done
k patch configmap banner-config --type=merge -p '{"data":{"feature":"enabled"}}'
