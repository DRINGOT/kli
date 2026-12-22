#!/usr/bin/env bash
# Solved when the api Deployment has a Ready pod that keeps its pod affinity.
set -uo pipefail
NS="${LAB_NS:-lab-pod-affinity-unmatched}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment api -o 'jsonpath={.spec.template.spec.affinity.podAffinity}' 2>/dev/null)" ]]; then
    echo "deployment/api must keep its pod affinity"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api has no Ready pod yet"
exit 1
