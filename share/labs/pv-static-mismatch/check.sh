#!/usr/bin/env bash
# Solved when PVC archive is bound to the static PV and archive is Ready.
set -uo pipefail
NS="${LAB_NS:-lab-pv-static-mismatch}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k rollout status deployment/archive --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    echo "deployment/archive has no Ready pod yet"
    exit 1
fi
vol=$(k get pvc archive -o 'jsonpath={.spec.volumeName}' 2>/dev/null)
if [[ "$vol" != "$NS-archive" ]]; then
    echo "pvc/archive is not bound to $NS-archive"
    exit 1
fi
exit 0
