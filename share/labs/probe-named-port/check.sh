#!/usr/bin/env bash
# Solved when quote is Ready with a named-port HTTP readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-probe-named-port}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
port=$(k get deployment quote -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe.httpGet.port}' 2>/dev/null)
if [[ -z "$port" || "$port" =~ ^[0-9]+$ ]]; then
    echo "deployment/quote must keep an HTTP readiness probe on a port name"
    exit 1
fi
if k rollout status deployment/quote --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/quote has no Ready pod yet"
exit 1
