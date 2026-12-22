#!/usr/bin/env bash
# Solved when uploads has a Ready pod on the claim uploads-data.
set -uo pipefail
NS="${LAB_NS:-lab-pvc-claim-name}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
claim=$(k get deployment uploads -o 'jsonpath={.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}' 2>/dev/null)
if [[ "$claim" != uploads-data ]]; then
    echo "deployment/uploads does not use the claim uploads-data"
    exit 1
fi
if k rollout status deployment/uploads --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/uploads has no Ready pod yet"
exit 1
