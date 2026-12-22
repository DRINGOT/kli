#!/usr/bin/env bash
# The validator waits for a file that only the second init container writes.
set -euo pipefail
NS="${LAB_NS:-lab-init-order}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: site
spec:
  replicas: 1
  selector:
    matchLabels: {app: site}
  template:
    metadata:
      labels: {app: site}
    spec:
      terminationGracePeriodSeconds: 1
      volumes:
        - name: work
          emptyDir: {}
      initContainers:
        - name: validate-config
          image: busybox:1.36
          command: ["sh", "-c", "until [ -f /work/site.conf ]; do echo waiting for /work/site.conf; sleep 2; done; grep -q listen /work/site.conf && echo config valid"]
          volumeMounts:
            - {name: work, mountPath: /work}
        - name: render-config
          image: busybox:1.36
          command: ["sh", "-c", "echo 'listen 8080' > /work/site.conf && echo config rendered"]
          volumeMounts:
            - {name: work, mountPath: /work}
      containers:
        - name: site
          image: busybox:1.36
          command: ["sh", "-c", "cat /work/site.conf; touch /tmp/ready; exec sleep 3600"]
          volumeMounts:
            - {name: work, mountPath: /work}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
