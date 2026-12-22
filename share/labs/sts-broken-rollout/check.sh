#!/usr/bin/env bash
# Solved when statefulset kv has 2 Ready replicas with a readiness probe.
set -uo pipefail
NS="${LAB_NS:-lab-sts-broken-rollout}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get statefulset kv -o 'jsonpath={.spec.template.spec.containers[0].readinessProbe}' 2>/dev/null)" ]]; then
    echo "statefulset/kv must keep a readiness probe"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ready=$(k get statefulset kv -o 'jsonpath={.status.readyReplicas}' 2>/dev/null)
    (( ${ready:-0} >= 2 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "statefulset/kv does not have 2 Ready replicas"
exit 1
