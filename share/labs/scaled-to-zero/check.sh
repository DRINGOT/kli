#!/usr/bin/env bash
# Solved when the frontend Deployment has at least 2 Ready replicas.
set -uo pipefail
NS="${LAB_NS:-lab-scaled-to-zero}"
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ready=$(kubectl --context kind-kli-lab -n "$NS" get deployment frontend \
        -o 'jsonpath={.status.readyReplicas}' 2>/dev/null)
    (( ${ready:-0} >= 2 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "deployment/frontend has ${ready:-0} Ready replica(s), expected 2"
exit 1
