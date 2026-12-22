#!/usr/bin/env bash
# Solved when the shop Deployment has a Ready pod (both containers).
set -uo pipefail
NS="${LAB_NS:-lab-sidecar-crash}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/shop \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/shop has no Ready pod yet"
exit 1
