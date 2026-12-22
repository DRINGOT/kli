#!/usr/bin/env bash
# Solved when site is Ready with an HTTP readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-probe-path-404}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment site -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe.httpGet}' 2>/dev/null)" ]]; then
    echo "deployment/site must keep an HTTP readiness probe"
    exit 1
fi
if k rollout status deployment/site --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/site has no Ready pod yet"
exit 1
