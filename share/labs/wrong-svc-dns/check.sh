#!/usr/bin/env bash
# Solved when the frontend Deployment has a Ready pod (its probe reaches the backend).
set -uo pipefail
NS="${LAB_NS:-lab-wrong-svc-dns}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/frontend \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/frontend has no Ready pod yet"
exit 1
