#!/usr/bin/env bash
# Solved when the shop Service has at least one endpoint address.
set -uo pipefail
NS="${LAB_NS:-lab-svc-selector}"
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    ips=$(kubectl --context kind-kli-lab -n "$NS" get endpointslices \
        -l kubernetes.io/service-name=shop \
        -o 'jsonpath={.items[*].endpoints[*].addresses[*]}' 2>/dev/null)
    [[ -n "$ips" ]] && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "service/shop has no endpoints"
exit 1
