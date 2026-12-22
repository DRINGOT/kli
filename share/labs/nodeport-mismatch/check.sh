#!/usr/bin/env bash
# Solved when the client reaches web on port 30080 of its node.
set -uo pipefail
NS="${LAB_NS:-lab-nodeport-mismatch}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    if k exec deployment/client -- sh -c 'wget -q -T 2 -O /dev/null "http://$HOST_IP:30080/"' >/dev/null 2>&1; then
        exit 0
    fi
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "port 30080 of the node does not answer"
exit 1
