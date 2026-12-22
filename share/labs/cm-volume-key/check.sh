#!/usr/bin/env bash
# Solved when the render Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-cm-volume-key}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/render \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/render has no Ready pod yet"
exit 1
