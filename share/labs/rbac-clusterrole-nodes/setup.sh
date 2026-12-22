#!/usr/bin/env bash
# Nodes are cluster-scoped: a namespaced Role cannot grant them.
set -euo pipefail
NS="${LAB_NS:-lab-rbac-clusterrole-nodes}"
kubectl --context kind-kli-lab -n "$NS" apply -f - <<'YAML'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: node-watcher
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: node-reader
rules:
  - apiGroups: [""]
    resources: [nodes]
    verbs: [get, list, watch]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: node-watcher
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: node-reader
subjects:
  - kind: ServiceAccount
    name: node-watcher
YAML
