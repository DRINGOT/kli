#!/usr/bin/env bash
# Solved when the api Deployment has a Ready pod and still never pulls.
set -uo pipefail
NS="${LAB_NS:-lab-image-pull-never}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment api -o 'jsonpath={.spec.template.spec.containers[0].imagePullPolicy}' 2>/dev/null)" != Never ]]; then
    echo "deployment/api must keep imagePullPolicy: Never"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api has no Ready pod yet"
exit 1
