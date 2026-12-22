#!/usr/bin/env bash
# The PVC is uploads-data, the Deployment references uploads-pvc.
set -euo pipefail
NS="${LAB_NS:-lab-pvc-claim-name}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: uploads-data
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 100Mi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: uploads
spec:
  replicas: 1
  strategy: {type: Recreate}
  selector:
    matchLabels: {app: uploads}
  template:
    metadata:
      labels: {app: uploads}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: uploads
          image: busybox:1.36
          command: ["sh", "-c", "touch /data/.probe && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: data, mountPath: /data}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
      volumes:
        - name: data
          persistentVolumeClaim: {claimName: uploads-pvc}
YAML
