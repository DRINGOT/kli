#!/usr/bin/env bash
# Solved when legacy-db routes only to db pods and answers the client.
set -uo pipefail
NS="${LAB_NS:-lab-svc-endpoints-manual}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    stale=$(k get endpointslices -l kubernetes.io/service-name=legacy-db -o 'jsonpath={.items[*].endpoints[*].addresses[*]}' 2>/dev/null)
    if [[ "$stale" != *10.244.255.250* ]] &&
        k exec deployment/client -- wget -q -T 2 -O /dev/null http://legacy-db/ >/dev/null 2>&1; then
        exit 0
    fi
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "legacy-db does not route only to the db pods"
exit 1
