#!/usr/bin/env bash
# Solved when the spool Deployment has a Ready pod on a hostPath volume.
set -uo pipefail
NS="${LAB_NS:-lab-hostpath-type}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment spool -o 'jsonpath={.spec.template.spec.volumes[0].hostPath.path}' 2>/dev/null)" ]]; then
    echo "deployment/spool must keep its hostPath volume"
    exit 1
fi
# rollout status alone can answer before the controller has looked at a new
# Deployment: also ask for a Ready replica.
if k rollout status deployment/spool --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1 &&
   [[ "$(k get deployment spool -o 'jsonpath={.status.readyReplicas}' 2>/dev/null)" -ge 1 ]] 2>/dev/null; then
    exit 0
fi
echo "deployment/spool has no Ready pod yet"
exit 1
