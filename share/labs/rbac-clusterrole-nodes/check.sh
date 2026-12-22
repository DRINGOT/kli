#!/usr/bin/env bash
# Solved when node-watcher may list nodes, but not delete them.
set -uo pipefail
NS="${LAB_NS:-lab-rbac-clusterrole-nodes}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
SA="system:serviceaccount:$NS:node-watcher"
if [[ "$(kubectl --context kind-kli-lab auth can-i delete nodes --as="$SA" 2>/dev/null)" == yes ]]; then
    echo "serviceaccount/node-watcher may delete nodes: grant listing only"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    [[ "$(kubectl --context kind-kli-lab auth can-i list nodes --as="$SA" 2>/dev/null)" == yes ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "serviceaccount/node-watcher still cannot list nodes"
exit 1
