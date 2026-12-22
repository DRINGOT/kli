#!/usr/bin/env bash
# Solved when the builder Deployment has a Ready pod running as ServiceAccount builder.
set -uo pipefail
NS="${LAB_NS:-lab-missing-sa}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment builder -o 'jsonpath={.spec.template.spec.serviceAccountName}' 2>/dev/null)" != builder ]]; then
    echo "deployment/builder must keep serviceAccountName: builder"
    exit 1
fi
if k rollout status deployment/builder --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/builder has no Ready pod yet"
exit 1
