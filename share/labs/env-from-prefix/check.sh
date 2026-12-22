#!/usr/bin/env bash
# Solved when the cache-api Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-env-from-prefix}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/cache-api \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/cache-api has no Ready pod yet"
exit 1
