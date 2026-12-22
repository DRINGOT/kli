#!/usr/bin/env bash
# Solved when the proxy Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-cm-mount-path}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/proxy \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/proxy has no Ready pod yet"
exit 1
