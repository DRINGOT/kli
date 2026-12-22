#!/usr/bin/env bash
# Solved when Job resize has completed.
set -uo pipefail
NS="${LAB_NS:-lab-job-parallelism-zero}"
if kubectl --context kind-kli-lab -n "$NS" wait --for=condition=complete job/resize \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "job/resize has not completed"
exit 1
