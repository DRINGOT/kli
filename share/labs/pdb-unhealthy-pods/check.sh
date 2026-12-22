#!/usr/bin/env bash
# Solved when PDB web (unchanged) allows a disruption.
set -uo pipefail
NS="${LAB_NS:-lab-pdb-unhealthy-pods}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get pdb web -o 'jsonpath={.spec.maxUnavailable}' 2>/dev/null)" != 1 ]]; then
    echo "pdb/web must keep maxUnavailable: 1"
    exit 1
fi
deadline=$(( $(date +%s) + ${LAB_CHECK_TIMEOUT:-20} ))
while :; do
    allowed=$(k get pdb web -o 'jsonpath={.status.disruptionsAllowed}' 2>/dev/null)
    (( ${allowed:-0} >= 1 )) && exit 0
    (( $(date +%s) >= deadline )) && break
    sleep 1
done
echo "pdb/web allows no disruption"
exit 1
