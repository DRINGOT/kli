#!/usr/bin/env bash
# Solved when the gateway Deployment has a Ready pod with a subPath mount.
set -uo pipefail
NS="${LAB_NS:-lab-subpath-missing-key}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment gateway -o 'jsonpath={.spec.template.spec.containers[0].volumeMounts[0].subPath}' 2>/dev/null)" ]]; then
    echo "deployment/gateway must keep its subPath mount"
    exit 1
fi
if k rollout status deployment/gateway --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/gateway has no Ready pod yet"
exit 1
