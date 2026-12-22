#!/usr/bin/env bash
# Solved when the web Deployment has a Ready pod (both containers).
set -uo pipefail
NS="${LAB_NS:-lab-emptydir-not-shared}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/web \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/web has no Ready pod yet"
exit 1
