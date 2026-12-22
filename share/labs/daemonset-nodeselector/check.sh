#!/usr/bin/env bash
# Solved when log-agent runs a Ready pod on every node.
set -uo pipefail
NS="${LAB_NS:-lab-daemonset-nodeselector}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    want=$(kubectl --context kind-kli-lab get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')
    ready=$(k get daemonset log-agent -o 'jsonpath={.status.numberReady}' 2>/dev/null)
    (( ${ready:-0} >= ${want:-1} && ${ready:-0} > 0 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "daemonset/log-agent is not Ready on every node"
exit 1
