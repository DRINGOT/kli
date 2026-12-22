#!/usr/bin/env bash
# Solved when the invoice Deployment has a Ready pod with a readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-image-then-probe}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment invoice -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe}' 2>/dev/null)" ]]; then
    echo "deployment/invoice must keep a readiness probe"
    exit 1
fi
if k rollout status deployment/invoice --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/invoice has no Ready pod yet"
exit 1
