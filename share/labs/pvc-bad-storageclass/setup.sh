#!/usr/bin/env bash
# The PVC asks for StorageClass fast-ssd, which only exists in production.
set -euo pipefail
NS="${LAB_NS:-lab-pvc-bad-storageclass}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
spec:
  storageClassName: fast-ssd
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 100Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: db
spec:
  replicas: 1
  strategy: {type: Recreate}
  selector:
    matchLabels: {app: db}
  template:
    metadata:
      labels: {app: db}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: db
          image: busybox:1.36
          command: ["sh", "-c", "date > /data/started; touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: data, mountPath: /data}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
      volumes:
        - name: data
          persistentVolumeClaim: {claimName: data}
YAML
