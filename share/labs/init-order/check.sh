#!/usr/bin/env bash
# Solved when site is Ready and still has both init containers.
set -uo pipefail
NS="${LAB_NS:-lab-init-order}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
n=$(k get deployment site -o 'jsonpath={.spec.template.spec.initContainers[*].name}' 2>/dev/null | wc -w)
if (( n != 2 )); then
    echo "deployment/site must keep its 2 init containers"
    exit 1
fi
if k rollout status deployment/site --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/site has no Ready pod yet"
exit 1
