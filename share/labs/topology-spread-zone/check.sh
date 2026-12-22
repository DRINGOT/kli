#!/usr/bin/env bash
# Solved when frontend has 2 Ready replicas and keeps a topology spread constraint.
set -uo pipefail
NS="${LAB_NS:-lab-topology-spread-zone}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment frontend -o 'jsonpath={.spec.template.spec.topologySpreadConstraints}' 2>/dev/null)" ]]; then
    echo "deployment/frontend must keep a topology spread constraint"
    exit 1
fi
if k rollout status deployment/frontend --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/frontend does not have 2 Ready replicas yet"
exit 1
