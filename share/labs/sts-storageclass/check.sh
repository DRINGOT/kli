#!/usr/bin/env bash
# Solved when queue is Ready and its claim data-queue-0 is Bound.
set -uo pipefail
NS="${LAB_NS:-lab-sts-storageclass}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ready=$(k get statefulset queue -o 'jsonpath={.status.readyReplicas}' 2>/dev/null)
    phase=$(k get pvc data-queue-0 -o 'jsonpath={.status.phase}' 2>/dev/null)
    (( ${ready:-0} >= 1 )) && [[ "$phase" == Bound ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "statefulset/queue is not Ready on a Bound claim"
exit 1
