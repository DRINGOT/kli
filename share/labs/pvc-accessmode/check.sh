#!/usr/bin/env bash
# Solved when PVC media is Bound and the media Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-pvc-accessmode}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k rollout status deployment/media --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    echo "deployment/media has no Ready pod yet"
    exit 1
fi
phase=$(k get pvc media -o 'jsonpath={.status.phase}' 2>/dev/null)
if [[ "$phase" != Bound ]]; then
    echo "pvc/media is ${phase:-missing}, not Bound"
    exit 1
fi
exit 0
