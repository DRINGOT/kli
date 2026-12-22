#!/usr/bin/env bash
# The Role grants deployments in the core group (""), not in "apps".
set -euo pipefail
NS="${LAB_NS:-lab-rbac-apigroup}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
k apply -f - <<YAML
apiVersion: v1
kind: ServiceAccount
metadata:
  name: deployer
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: deployment-reader
rules:
  - apiGroups: [""]
    resources: [deployments]
    verbs: [get, list, watch]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: deployer-deployment-reader
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: deployment-reader
subjects:
  - kind: ServiceAccount
    name: deployer
    namespace: $NS
YAML
