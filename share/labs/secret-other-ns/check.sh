#!/usr/bin/env bash
# Solved when the mailer Deployment has a Ready pod.
set -uo pipefail
NS="${LAB_NS:-lab-secret-other-ns}"
if kubectl --context kind-kli-lab -n "$NS" rollout status deployment/mailer \
    --timeout="${LAB_CHECK_TIMEOUT:-20}s" >/dev/null 2>&1; then
    exit 0
fi
echo "deployment/mailer has no Ready pod yet"
exit 1
