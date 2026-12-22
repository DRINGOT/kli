#!/usr/bin/env bash
# Both replicas want hostPort 18080 on the only node.
set -euo pipefail
NS="${LAB_NS:-lab-hostport-conflict}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ingress-proxy
spec:
  replicas: 2
  selector:
    matchLabels: {app: ingress-proxy}
  template:
    metadata:
      labels: {app: ingress-proxy}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: ingress-proxy
          image: busybox:1.36
          command: ["sh", "-c", "mkdir -p /www && echo proxy > /www/index.html && exec httpd -f -p 8080 -h /www"]
          ports:
            - {containerPort: 8080, hostPort: 18080}
          readinessProbe:
            tcpSocket: {port: 8080}
            periodSeconds: 2
YAML
