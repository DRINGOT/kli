#!/usr/bin/env bash
# Solved when ledger runs and the namespace still enforces restricted.
set -uo pipefail
NS="${LAB_NS:-lab-pod-security-restricted}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
lvl=$(kubectl --context kind-kli-lab get namespace "$NS" -o 'jsonpath={.metadata.labels.pod-security\.kubernetes\.io/enforce}' 2>/dev/null)
if [[ "$lvl" != restricted ]]; then
    echo "namespace $NS must keep enforcing restricted"
    exit 1
fi
if k rollout status deployment/ledger --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/ledger has no Ready pod yet"
exit 1
