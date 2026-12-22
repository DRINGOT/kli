#!/usr/bin/env bash
# Solved when cronjob cleanup runs every 5 minutes and one of its Jobs succeeded.
set -uo pipefail
NS="${LAB_NS:-lab-cronjob-schedule-never}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get cronjob cleanup -o 'jsonpath={.spec.schedule}' 2>/dev/null)" != "*/5 * * * *" ]]; then
    echo "cronjob/cleanup does not run every 5 minutes"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ok=$(k get jobs -l app=cleanup -o 'jsonpath={.items[*].status.succeeded}' 2>/dev/null)
    [[ "$ok" == *1* ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "no Job of cronjob/cleanup has completed yet"
exit 1
