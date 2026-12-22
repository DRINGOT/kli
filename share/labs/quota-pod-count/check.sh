#!/usr/bin/env bash
# Solved when the queue Deployment has 3 Ready replicas.
set -uo pipefail
NS="${LAB_NS:-lab-quota-pod-count}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ready=$(k get deployment queue -o 'jsonpath={.status.readyReplicas}' 2>/dev/null)
    (( ${ready:-0} >= 3 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "deployment/queue does not have 3 Ready replicas yet"
exit 1
