#!/usr/bin/env bash
# Solved when the liveness probe targets the served port and web is Ready without restarts.
set -uo pipefail
NS="${LAB_NS:-lab-liveness-port}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
port=$(k get deployment web -o 'jsonpath={.spec.template.spec.containers[0].livenessProbe.httpGet.port}' 2>/dev/null)
case "$port" in
    8080|http) ;;
    "") echo "deployment/web must keep an HTTP liveness probe: fix it, do not remove it"; exit 1 ;;
    *) echo "the liveness probe of deployment/web still checks port $port"; exit 1 ;;
esac
if ! k rollout status deployment/web --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    echo "deployment/web has no Ready pod yet"
    exit 1
fi
restarts=$(k get pods -l app=web -o 'jsonpath={.items[*].status.containerStatuses[*].restartCount}' 2>/dev/null)
for r in $restarts; do
    if [[ "$r" != 0 ]]; then
        echo "a web pod still restarts; wait for the old pod to go away"
        exit 1
    fi
done
exit 0
