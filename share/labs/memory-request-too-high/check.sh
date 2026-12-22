#!/usr/bin/env bash
# Solved when the analytics Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-memory-request-too-high}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/analytics \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/analytics has no Ready pod yet"
exit 1
