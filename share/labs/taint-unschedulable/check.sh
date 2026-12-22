#!/usr/bin/env bash
# Solved when the batch Deployment has a Ready pod (taint removed or tolerated).
set -uo pipefail
NS="${LAB_NS:-lab-taint-unschedulable}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/batch \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/batch has no Ready pod yet"
exit 1
