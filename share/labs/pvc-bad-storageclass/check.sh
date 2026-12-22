#!/usr/bin/env bash
# Solved when PVC data is Bound and the db Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-pvc-bad-storageclass}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k rollout status deployment/db --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    echo "deployment/db has no Ready pod yet"
    exit 1
fi
phase=$(k get pvc data -o 'jsonpath={.status.phase}' 2>/dev/null)
if [[ "$phase" != Bound ]]; then
    echo "pvc/data is ${phase:-missing}, not Bound"
    exit 1
fi
exit 0
