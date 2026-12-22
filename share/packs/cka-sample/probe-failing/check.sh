#!/usr/bin/env bash
# Solved when the api Deployment has a Ready pod that still has a readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-cka-sample-probe-failing}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
probe=$(k get deployment api -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe}' 2>/dev/null)
if [[ -z "$probe" ]]; then
    echo "deployment/api must keep a readiness probe: fix it, do not remove it"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api has no Ready pod yet"
exit 1
