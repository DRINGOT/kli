#!/usr/bin/env bash
# Solved when etl is Ready and the nodes keep the dedicated taint.
set -uo pipefail
NS="${LAB_NS:-lab-toleration-value}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(kubectl --context kind-kli-lab get nodes -o 'jsonpath={.items[*].spec.taints[?(@.key=="kli-lab/dedicated")].key}' 2>/dev/null)" ]]; then
    echo "the kli-lab/dedicated taint must stay on the nodes"
    exit 1
fi
if k rollout status deployment/etl --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/etl has no Ready pod yet"
exit 1
