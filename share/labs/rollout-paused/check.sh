#!/usr/bin/env bash
# Solved when the api rollout is resumed and complete on APP_VERSION=2.
set -uo pipefail
NS="${LAB_NS:-lab-rollout-paused}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment api -o 'jsonpath={.spec.paused}' 2>/dev/null)" == true ]]; then
    echo "deployment/api is paused"
    exit 1
fi
if [[ "$(k get deployment api -o 'jsonpath={.spec.template.spec.containers[0].env[?(@.name=="APP_VERSION")].value}' 2>/dev/null)" != 2 ]]; then
    echo "deployment/api no longer asks for APP_VERSION=2"
    exit 1
fi
if k rollout status deployment/api --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "the rollout of deployment/api is not complete"
exit 1
