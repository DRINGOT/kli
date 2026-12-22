#!/usr/bin/env bash
# Solved when the worker Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-client-wrong-port}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/worker \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/worker has no Ready pod yet"
exit 1
