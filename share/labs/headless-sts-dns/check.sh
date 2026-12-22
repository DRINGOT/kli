#!/usr/bin/env bash
# Solved when the client resolves and reaches db-0.db-headless.
set -uo pipefail
NS="${LAB_NS:-lab-headless-sts-dns}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    if k exec deployment/client -- wget -q -T 2 -O /dev/null http://db-0.db-headless:8080/ >/dev/null 2>&1; then
        exit 0
    fi
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "the client pod cannot reach db-0.db-headless"
exit 1
