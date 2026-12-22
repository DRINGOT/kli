#!/usr/bin/env bash
# Solved when the worker Deployment has a Ready pod and the quota still exists.
set -uo pipefail
NS="${LAB_NS:-lab-quota-limits}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k get resourcequota compute >/dev/null 2>&1; then
    echo "resourcequota/compute must stay: fix the Deployment"
    exit 1
fi
if k rollout status deployment/worker --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/worker has no Ready pod yet"
exit 1
