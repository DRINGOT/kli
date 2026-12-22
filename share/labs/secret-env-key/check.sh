#!/usr/bin/env bash
# Solved when the orders Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-secret-env-key}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/orders \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/orders has no Ready pod yet"
exit 1
