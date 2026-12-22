#!/usr/bin/env bash
# Solved when the search Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-configmap-bad-value}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/search \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/search has no Ready pod yet"
exit 1
