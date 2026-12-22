#!/usr/bin/env bash
# Solved when api is rolled out on VERSION=2 under the 2-pod quota.
set -uo pipefail
NS="${LAB_NS:-lab-rollout-quota-surge}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get resourcequota pods -o 'jsonpath={.spec.hard.pods}' 2>/dev/null)" != 2 ]]; then
    echo "resourcequota/pods must keep its limit of 2 pods"
    exit 1
fi
if [[ "$(k get deployment api -o 'jsonpath={.spec.template.spec.containers[0].env[?(@.name=="VERSION")].value}' 2>/dev/null)" != 2 ]]; then
    echo "deployment/api must deploy VERSION=2"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/api rollout is not complete"
exit 1
