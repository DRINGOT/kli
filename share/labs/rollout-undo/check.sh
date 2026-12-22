#!/usr/bin/env bash
# Solved when the web rollout is complete on the busybox:1.36 image.
set -uo pipefail
NS="${LAB_NS:-lab-rollout-undo}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
image=$(k get deployment web -o 'jsonpath={.spec.template.spec.containers[0].image}' 2>/dev/null)
if [[ "$image" != busybox:1.36 ]]; then
    echo "deployment/web still deploys ${image:-nothing}"
    exit 1
fi
if k rollout status deployment/web --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "the rollout of deployment/web is not complete"
exit 1
