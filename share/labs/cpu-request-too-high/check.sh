#!/usr/bin/env bash
# Solved when the encoder Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-cpu-request-too-high}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/encoder \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/encoder has no Ready pod yet"
exit 1
