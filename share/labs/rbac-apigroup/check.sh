#!/usr/bin/env bash
# Solved when deployer may list deployments.apps, but not delete them.
set -uo pipefail
NS="${LAB_NS:-lab-rbac-apigroup}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
SA="system:serviceaccount:$NS:deployer"
if [[ "$(k auth can-i delete deployments.apps --as="$SA" 2>/dev/null)" == yes ]]; then
    echo "serviceaccount/deployer may delete deployments: grant reading only"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    [[ "$(k auth can-i list deployments.apps --as="$SA" 2>/dev/null)" == yes ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "serviceaccount/deployer still cannot list deployments.apps"
exit 1
