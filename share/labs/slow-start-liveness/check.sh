#!/usr/bin/env bash
# Solved when search is Ready without restarts and keeps its liveness probe.
set -uo pipefail
NS="${LAB_NS:-lab-slow-start-liveness}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment search -o 'jsonpath={.spec.template.spec.containers[0].livenessProbe.failureThreshold}' 2>/dev/null)" != 2 ]]; then
    echo "deployment/search must keep its liveness probe as it is"
    exit 1
fi
if k rollout status deployment/search --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    restarts=$(k get pods -l app=search -o 'jsonpath={.items[*].status.containerStatuses[*].restartCount}' 2>/dev/null)
    for r in $restarts; do
        [[ "$r" == 0 ]] || { echo "a search pod has restarted"; exit 1; }
    done
    exit 0
fi
echo "deployment/search has no Ready pod yet"
exit 1
