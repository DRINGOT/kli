#!/usr/bin/env bash
# Solved when the docs Deployment has a Ready pod with a readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-readiness-port}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment docs -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe}' 2>/dev/null)" ]]; then
    echo "deployment/docs must keep a readiness probe"
    exit 1
fi
if k rollout status deployment/docs --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/docs has no Ready pod yet"
exit 1
