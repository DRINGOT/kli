#!/usr/bin/env bash
# Solved when the api rollout completes with minReadySeconds of 10 or less.
set -uo pipefail
NS="${LAB_NS:-lab-min-ready-seconds}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
mrs=$(k get deployment api -o 'jsonpath={.spec.minReadySeconds}' 2>/dev/null)
if (( ${mrs:-0} > 10 )); then
    echo "deployment/api waits ${mrs}s before a pod is available"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api rollout is not complete"
exit 1
