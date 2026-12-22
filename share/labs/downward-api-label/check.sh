#!/usr/bin/env bash
# Solved when the tracker Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-downward-api-label}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/tracker \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/tracker has no Ready pod yet"
exit 1
