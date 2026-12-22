#!/usr/bin/env bash
# Solved when the thumbs Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-memory-unit-typo}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/thumbs \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/thumbs has no Ready pod yet"
exit 1
