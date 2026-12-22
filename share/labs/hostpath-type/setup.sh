#!/usr/bin/env bash
# hostPath type Directory on a path that does not exist on the node.
set -euo pipefail
NS="${LAB_NS:-lab-hostpath-type}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
SPOOL="/tmp/kli-lab-spool-$(date +%s)"
k apply -f - <<YAML
apiVersion: apps/v1
kind: Deployment
metadata:
  name: spool
spec:
  replicas: 1
  selector:
    matchLabels: {app: spool}
  template:
    metadata:
      labels: {app: spool}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: spool
          hostPath: {path: $SPOOL, type: Directory}
      containers:
        - name: spool
          image: busybox:1.36
          command: ["sh", "-c", "date > /spool/started && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: spool, mountPath: /spool}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
