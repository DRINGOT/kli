#!/usr/bin/env bash
# volumeClaimTemplates ask for StorageClass fast-ssd, which does not exist.
set -euo pipefail
NS="${LAB_NS:-lab-sts-storageclass}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: queue
spec:
  serviceName: queue
  replicas: 1
  selector:
    matchLabels: {app: queue}
  template:
    metadata:
      labels: {app: queue}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: queue
          image: busybox:1.36
          command: ["sh", "-c", "date >> /data/boot && touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: data, mountPath: /data}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
  volumeClaimTemplates:
    - metadata:
        name: data
      spec:
        storageClassName: fast-ssd
        accessModes: [ReadWriteOnce]
        resources:
          requests: {storage: 100Mi}
YAML
