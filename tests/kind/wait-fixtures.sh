#!/usr/bin/env bash
# Block until the fixtures show the failure each test expects: a fresh cluster
# needs a minute for back-offs, OOM kills and metrics to appear.
set -uo pipefail
# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
assert_kind_context || exit 1

until_true() {
    local label="$1" timeout="$2" i=0
    shift 2
    until "$@" >/dev/null 2>&1; do
        i=$((i + 2))
        if (( i >= timeout )); then
            echo "timeout: $label" >&2
            return 1
        fi
        sleep 2
    done
    echo "ok: $label"
}

waiting_reason() {
    grep -q "$2" < <(kubectl get pods -n "$1" -o jsonpath='{range .items[*]}{range .status.containerStatuses[*]}{.state.waiting.reason}{" "}{.lastState.terminated.reason}{"\n"}{end}{end}')
}
job_failed() {
    [[ "$(kubectl get job broken -n failed-job -o jsonpath='{.status.failed}')" -ge 1 ]]
}

rc=0
# The first wait also covers a cold cluster pulling its images (slow on CI).
until_true "crashloop restarts"   300 waiting_reason crashloop CrashLoopBackOff || rc=1
until_true "oom kill"             180 waiting_reason oom OOMKilled || rc=1
until_true "image pull back-off"  180 waiting_reason imagepull 'ImagePullBackOff\|ErrImagePull' || rc=1
until_true "config error"         120 waiting_reason configerror CreateContainerConfigError || rc=1
until_true "job failed"           120 job_failed || rc=1
until_true "chatty rollout"       180 kubectl -n logs rollout status deployment/chatty --timeout=5s || rc=1
until_true "shell pods ready"     180 kubectl -n shells wait pod --all --for=condition=Ready --timeout=5s || rc=1
until_true "pod metrics"          240 kubectl top pods -n overprovisioned || rc=1
exit "$rc"
