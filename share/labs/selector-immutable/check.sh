#!/usr/bin/env bash
# Solved when http://payments answers and the Deployment selects app=payments.
set -uo pipefail
NS="${LAB_NS:-lab-selector-immutable}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
sel=$(k get deployment payments -o 'jsonpath={.spec.selector.matchLabels.app}' 2>/dev/null)
if [[ "$sel" != payments ]]; then
    echo "deployment/payments must select app=payments"
    exit 1
fi
if [[ "$(k get service payments -o 'jsonpath={.spec.selector.app}' 2>/dev/null)" != payments ]]; then
    echo "service/payments must not change"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    if k exec deployment/client -- wget -q -T 2 -O /dev/null http://payments/ >/dev/null 2>&1; then
        exit 0
    fi
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "the client pod cannot reach http://payments"
exit 1
