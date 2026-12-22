#!/usr/bin/env bash
# Solved when the report Deployment has a Ready pod and the LimitRange still exists.
set -uo pipefail
NS="${LAB_NS:-lab-limitrange-max}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k get limitrange container-limits >/dev/null 2>&1; then
    echo "limitrange/container-limits must stay: fix the Deployment"
    exit 1
fi
if k rollout status deployment/report --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/report has no Ready pod yet"
exit 1
