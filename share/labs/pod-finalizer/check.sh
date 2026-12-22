#!/usr/bin/env bash
# Solved when pod legacy-worker is gone.
set -uo pipefail
NS="${LAB_NS:-lab-pod-finalizer}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    k get pod legacy-worker >/dev/null 2>&1 || exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "pod/legacy-worker still exists"
exit 1
