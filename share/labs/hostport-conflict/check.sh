#!/usr/bin/env bash
# Solved when ingress-proxy has 2 Ready replicas.
set -uo pipefail
NS="${LAB_NS:-lab-hostport-conflict}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/ingress-proxy \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/ingress-proxy does not have 2 Ready replicas yet"
exit 1
