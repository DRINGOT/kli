#!/usr/bin/env bash
# Solved when Job migrate has completed and the bare pod is gone.
set -uo pipefail
NS="${LAB_NS:-lab-pod-restart-always}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if k get pod migrate >/dev/null 2>&1; then
    echo "the bare pod migrate still exists"
    exit 1
fi
if k wait --for=condition=complete job/migrate --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "job/migrate has not completed"
exit 1
