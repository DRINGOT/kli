#!/usr/bin/env bash
# The pod mounts Secret gateway-tls, which was never created.
set -euo pipefail
NS="${LAB_NS:-lab-secret-volume-missing}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: gateway
spec:
  replicas: 1
  selector:
    matchLabels: {app: gateway}
  template:
    metadata:
      labels: {app: gateway}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: gateway
          image: busybox:1.36
          command: ["sh", "-c", "ls /etc/tls/tls.crt /etc/tls/tls.key && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: tls, mountPath: /etc/tls, readOnly: true}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
      volumes:
        - name: tls
          secret: {secretName: gateway-tls}
YAML
