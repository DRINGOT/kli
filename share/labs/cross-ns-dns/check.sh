#!/usr/bin/env bash
# Solved when the shop Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-cross-ns-dns}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/shop \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/shop has no Ready pod yet"
exit 1
