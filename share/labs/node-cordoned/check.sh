#!/usr/bin/env bash
# Solved when the ledger Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-node-cordoned}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/ledger \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/ledger has no Ready pod yet"
exit 1
