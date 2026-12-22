#!/usr/bin/env bash
# Solved when vendor-agent runs with an unmodified spec and the quota in place.
set -uo pipefail
NS="${LAB_NS:-lab-quota-needs-limitrange}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if ! k get resourcequota compute >/dev/null 2>&1; then
    echo "resourcequota/compute must stay"
    exit 1
fi
res=$(k get deployment vendor-agent -o 'jsonpath={.spec.template.spec.containers[0].resources}' 2>/dev/null)
if [[ -n "$res" && "$res" != "{}" ]]; then
    echo "deployment/vendor-agent must not be edited: give the namespace defaults instead"
    exit 1
fi
if k rollout status deployment/vendor-agent --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/vendor-agent has no Ready pod yet"
exit 1
