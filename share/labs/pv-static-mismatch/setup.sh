#!/usr/bin/env bash
# The claim asks for 2Gi of class manual; the only manual PV has 1Gi.
set -euo pipefail
NS="${LAB_NS:-lab-pv-static-mismatch}"
kubectl --context kind-kli-lab delete pv "$NS-archive" --ignore-not-found --timeout=60s
kubectl --context kind-kli-lab apply -f - <<YAML
apiVersion: v1
kind: PersistentVolume
metadata:
  name: $NS-archive
spec:
  storageClassName: manual
  capacity: {storage: 1Gi}
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  hostPath: {path: /tmp/kli-lab-archive, type: DirectoryOrCreate}
YAML
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: archive
spec:
  storageClassName: manual
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 2Gi}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: archive
spec:
  replicas: 1
  strategy: {type: Recreate}
  selector:
    matchLabels: {app: archive}
  template:
    metadata:
      labels: {app: archive}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: archive
          persistentVolumeClaim: {claimName: archive}
      containers:
        - name: archive
          image: busybox:1.36
          command: ["sh", "-c", "date >> /archive/log && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: archive, mountPath: /archive}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
