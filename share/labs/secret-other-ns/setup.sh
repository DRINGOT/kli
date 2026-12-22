#!/usr/bin/env bash
# The Secret lives in another namespace; pods only read their own namespace.
set -euo pipefail
NS="${LAB_NS:-lab-secret-other-ns}"
VAULT="$NS-vault"
kubectl --context kind-kli-lab create namespace "$VAULT" --dry-run=client -o yaml | kubectl --context kind-kli-lab apply -f -
kubectl --context kind-kli-lab -n "$VAULT" create secret generic smtp-credentials --from-literal=password=m4il-s3cret
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mailer
spec:
  replicas: 1
  selector:
    matchLabels: {app: mailer}
  template:
    metadata:
      labels: {app: mailer}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: mailer
          image: busybox:1.36
          command: ["sh", "-c", "echo smtp login ok; touch /tmp/ready; exec sleep 3600"]
          env:
            - name: SMTP_PASSWORD
              valueFrom:
                secretKeyRef: {name: smtp-credentials, key: password}
          readinessProbe:
            exec: {command: ["test", "-f", "/tmp/ready"]}
            periodSeconds: 2
YAML
