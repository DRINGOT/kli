#!/usr/bin/env bash
# The PVC asks for ReadWriteMany, which local-path cannot provision.
set -euo pipefail
NS="${LAB_NS:-lab-pvc-accessmode}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: media
spec:
  accessModes: [ReadWriteMany]
  resources:
    requests: {storage: 100Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: media
spec:
  replicas: 1
  strategy: {type: Recreate}
  selector:
    matchLabels: {app: media}
  template:
    metadata:
      labels: {app: media}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: media
          persistentVolumeClaim: {claimName: media}
      containers:
        - name: media
          image: busybox:1.36
          command: ["sh", "-c", "date > /media/started && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: media, mountPath: /media}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
