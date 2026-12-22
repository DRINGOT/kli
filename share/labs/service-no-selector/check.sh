#!/usr/bin/env bash
# Solved when the catalog Service has at least one endpoint address.
set -uo pipefail
NS="${LAB_NS:-lab-service-no-selector}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ips=$(k get endpointslices -l kubernetes.io/service-name=catalog -o 'jsonpath={.items[*].endpoints[*].addresses[*]}' 2>/dev/null)
    [[ -n "$ips" ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "service/catalog has no endpoints"
exit 1
