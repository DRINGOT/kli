#!/usr/bin/env bash
# Solved when the billing Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-env-missing}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/billing \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/billing has no Ready pod yet"
exit 1
