#!/usr/bin/env bash
# Solved when node-exporter is Ready and still on the host network.
set -uo pipefail
NS="${LAB_NS:-lab-hostnetwork-dns}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ "$(k get deployment node-exporter -o 'jsonpath={.spec.template.spec.hostNetwork}' 2>/dev/null)" != true ]]; then
    echo "deployment/node-exporter must keep hostNetwork: true"
    exit 1
fi
if k rollout status deployment/node-exporter --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/node-exporter has no Ready pod yet"
exit 1
