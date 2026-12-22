#!/usr/bin/env bash
# Solved when the cache Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-cka-sample-node-selector}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/cache \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/cache has no Ready pod yet"
exit 1
