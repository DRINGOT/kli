#!/usr/bin/env bash
# Solved when the api Deployment has a Ready pod and still enforces runAsNonRoot.
set -uo pipefail
NS="${LAB_NS:-lab-run-as-nonroot}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment api -o 'jsonpath={.spec.template.spec.securityContext.runAsNonRoot}' 2>/dev/null)" != true ]]; then
    echo "deployment/api must keep securityContext.runAsNonRoot: true"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api has no Ready pod yet"
exit 1
