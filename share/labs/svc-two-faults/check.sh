#!/usr/bin/env bash
# Solved when the client pod gets an HTTP answer from http://store.
set -uo pipefail
NS="${LAB_NS:-lab-svc-two-faults}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    if k exec deployment/client -- wget -q -T 2 -O /dev/null http://store/ >/dev/null 2>&1; then
        exit 0
    fi
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "the client pod cannot reach http://store"
exit 1
