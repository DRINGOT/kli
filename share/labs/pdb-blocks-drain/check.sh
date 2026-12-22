#!/usr/bin/env bash
# Solved when PDB web allows a disruption while web keeps 2 replicas.
set -uo pipefail
NS="${LAB_NS:-lab-pdb-blocks-drain}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
replicas=$(k get deployment web -o 'jsonpath={.spec.replicas}' 2>/dev/null)
if [[ "$replicas" != 2 ]]; then
    echo "deployment/web must keep 2 replicas (it has ${replicas:-none})"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    allowed=$(k get pdb web -o 'jsonpath={.status.disruptionsAllowed}' 2>/dev/null)
    (( ${allowed:-0} >= 1 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "pdb/web allows ${allowed:-0} disruption(s)"
exit 1
