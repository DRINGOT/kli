#!/usr/bin/env bash
# Solved when renderer has a Ready pod and the root filesystem is still read-only.
set -uo pipefail
NS="${LAB_NS:-lab-readonly-rootfs}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment renderer -o 'jsonpath={.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem}' 2>/dev/null)" != true ]]; then
    echo "deployment/renderer must keep readOnlyRootFilesystem: true"
    exit 1
fi
if k rollout status deployment/renderer --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/renderer has no Ready pod yet"
exit 1
