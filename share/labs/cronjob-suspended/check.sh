#!/usr/bin/env bash
# Solved when CronJob report is not suspended and one of its Jobs succeeded.
set -uo pipefail
NS="${LAB_NS:-lab-cronjob-suspended}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get cronjob report -o 'jsonpath={.spec.suspend}' 2>/dev/null)" == true ]]; then
    echo "cronjob/report is still suspended"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ok=$(k get jobs -l app=report -o 'jsonpath={.items[*].status.succeeded}' 2>/dev/null)
    [[ "$ok" == *1* ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "no Job of cronjob/report has completed yet"
exit 1
