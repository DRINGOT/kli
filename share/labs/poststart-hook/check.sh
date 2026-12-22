#!/usr/bin/env bash
# Solved when the agent Deployment has a Ready pod that keeps its postStart hook.
set -uo pipefail
NS="${LAB_NS:-lab-poststart-hook}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get deployment agent -o 'jsonpath={.spec.template.spec.containers[0].lifecycle.postStart}' 2>/dev/null)" ]]; then
    echo "deployment/agent must keep its postStart hook"
    exit 1
fi
if k rollout status deployment/agent --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/agent has no Ready pod yet"
exit 1
