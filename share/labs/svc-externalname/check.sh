#!/usr/bin/env bash
# Solved when the client pod gets an HTTP answer from http://payments.
set -uo pipefail
NS="${LAB_NS:-lab-svc-externalname}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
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
