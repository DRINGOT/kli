#!/usr/bin/env bash
# Solved when the indexer Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-priorityclass-missing}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/indexer \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/indexer has no Ready pod yet"
exit 1
