#!/usr/bin/env bash
# Solved when Job reindex has completed with a deadline set.
set -uo pipefail
NS="${LAB_NS:-lab-job-active-deadline}"
k() { kubectl --context kind-kli-lab -n "$NS" "$@"; }
if [[ -z "$(k get job reindex -o 'jsonpath={.spec.activeDeadlineSeconds}' 2>/dev/null)" ]]; then
    echo "job/reindex must keep an activeDeadlineSeconds"
    exit 1
fi
if k wait --for=condition=complete job/reindex --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "job/reindex has not completed"
exit 1
