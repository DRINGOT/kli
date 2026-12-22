#!/usr/bin/env bash
# Solved when the checkout Deployment has 2 Ready pods.
set -uo pipefail
NS="${LAB_NS:-lab-stale-config-env}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/checkout \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/checkout does not have 2 Ready pods yet"
exit 1
