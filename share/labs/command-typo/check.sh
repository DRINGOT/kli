#!/usr/bin/env bash
# Solved when the poller Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-command-typo}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/poller \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/poller has no Ready pod yet"
exit 1
