#!/usr/bin/env bash
# Solved when the app Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-missing-cm-key}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/app \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/app has no Ready pod yet"
exit 1
