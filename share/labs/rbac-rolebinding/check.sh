#!/usr/bin/env bash
# Solved when ServiceAccount monitor may list pods, but still not delete them.
set -uo pipefail
NS="${LAB_NS:-lab-rbac-rolebinding}"
SA="system:serviceaccount:$NS:monitor"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k auth can-i delete pods --as="$SA" 2>/dev/null)" == yes ]]; then
    echo "serviceaccount/monitor may delete pods: grant reading only"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    [[ "$(k auth can-i list pods --as="$SA" 2>/dev/null)" == yes ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "serviceaccount/monitor still cannot list pods"
exit 1
