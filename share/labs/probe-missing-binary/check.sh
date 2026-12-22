#!/usr/bin/env bash
# Solved when the status Deployment has a Ready pod with an exec readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-probe-missing-binary}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment status -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe.exec}' 2>/dev/null)" ]]; then
    echo "deployment/status must keep an exec readiness probe"
    exit 1
fi
if k rollout status deployment/status --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/status has no Ready pod yet"
exit 1
