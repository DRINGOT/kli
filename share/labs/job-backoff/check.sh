#!/usr/bin/env bash
# Solved when Job backup has succeeded.
set -uo pipefail
NS="${LAB_NS:-lab-job-backoff}"
if kubectl --context kind-kli-lab -n "$NS" wait --for=condition=complete job/backup \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "job/backup has not completed"
exit 1
