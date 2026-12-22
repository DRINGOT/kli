#!/usr/bin/env bash
# Solved when the cache Deployment has 3 Ready replicas and keeps a pod anti-affinity.
set -uo pipefail
NS="${LAB_NS:-lab-anti-affinity}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment cache -o 'jsonpath={.spec.template.spec.affinity.podAntiAffinity}' 2>/dev/null)" ]]; then
    echo "deployment/cache must keep spreading its pods: make the anti-affinity a preference"
    exit 1
fi
if k rollout status deployment/cache --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/cache does not have 3 Ready replicas yet"
exit 1
