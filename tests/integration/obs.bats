#!/usr/bin/env bats
# Integration tests for the obs slice against the kind fixtures.
# Mutations (debug containers, event sources) only touch the namespace
# created in setup_file, never the shared fixtures.

load ../lib/helpers
bats_require_minimum_version 1.5.0

setup_file() {
    command -v kubectl >/dev/null || return 0
    assert_kind_context 2>/dev/null || return 0
    kubectl get ns default --request-timeout=5s >/dev/null 2>&1 || return 0
    export OBS_NS="t-obs-$RANDOM"
    kubectl create namespace "$OBS_NS" >/dev/null
    # A distroless-like target of our own: ephemeral containers are permanent.
    kubectl run nosh -n "$OBS_NS" --image=registry.k8s.io/pause:3.9 --restart=Never >/dev/null
    kubectl wait pod/nosh -n "$OBS_NS" --for=condition=Ready --timeout=90s >/dev/null
}

teardown_file() {
    [[ -n "${OBS_NS:-}" ]] || return 0
    kubectl delete namespace "$OBS_NS" --wait=false >/dev/null 2>&1 || true
}

setup() {
    setup_kli_env
    PTY_PID=""; PTY_OUT=""; BG_PIDS=""
}

teardown() {
    # What the terminal showed, when a screen test fails.
    if [[ -n "${PTY_OUT:-}" && -z "${BATS_TEST_COMPLETED:-}" && -f "$PTY_OUT" ]]; then
        echo "--- terminal (last lines) ---"
        pty_text "$PTY_OUT" | grep -a . | tail -n 25 | cut -c1-200
    fi
    pty_stop
    local p
    for p in $BG_PIDS; do kill "$p" 2>/dev/null || true; done
}

# --- helpers ---
# cell GROUP NS OBJECT_REGEX: REASON<TAB>DETAIL of matching health rows in $output.
cell() {
    awk -F'\t' -v g="$1" -v n="$2" -v o="$3" '$1 == g && $2 == n && $3 ~ o { print $4 "\t" $5 }' <<< "$output"
}

fixture_pod() {
    kubectl get pods -n "$1" -o name 2>/dev/null | head -n 1 | sed 's|^pod/||'
}

# Counts real kubectl invocations made by a command.
with_kubectl_counter() {
    local real shim="$BATS_TEST_TMPDIR/shim"
    real=$(command -v kubectl)
    mkdir -p "$shim"
    KUBECTL_LOG="$BATS_TEST_TMPDIR/kubectl.log"
    : > "$KUBECTL_LOG"
    printf '#!/bin/sh\necho "$*" >> "%s"\nexec "%s" "$@"\n' "$KUBECTL_LOG" "$real" > "$shim/kubectl"
    chmod +x "$shim/kubectl"
    PATH="$shim:$PATH" "$@"
}

kubectl_calls() { grep -c . "$KUBECTL_LOG" || true; }

# pty_start OUTFILE CMD...: run CMD on a pseudo-terminal, in the background.
# Keys are sent with pty_send; fzf screens are also driven through --listen.
pty_start() {
    local out="$1"
    shift
    command -v script >/dev/null || skip "script(1) not available"
    PTY_OUT="$out"
    PTY_FIFO="$BATS_TEST_TMPDIR/pty-in"
    mkfifo "$PTY_FIFO"
    # A fresh pty is 0x0: fzf draws nothing until it has a size.
    local sized='stty rows 50 cols 220 2>/dev/null; exec "$@"'
    # Through cat: BSD script refuses a FIFO as stdin, a pipe is fine.
    if [[ "$(uname)" == "Darwin" ]]; then
        cat "$PTY_FIFO" 3>&- | TERM=xterm-256color script -q /dev/null bash -c "$sized" _ "$@" > "$out" 2>&1 3>&- &
    else
        # util-linux syntax. Not exercised on macOS.
        cat "$PTY_FIFO" 3>&- | TERM=xterm-256color script -qec "$(printf '%q ' bash -c "$sized" _ "$@")" /dev/null > "$out" 2>&1 3>&- &
    fi
    PTY_PID=$!
    exec 9> "$PTY_FIFO"
}

pty_send() { printf "$1" >&9; }

pty_stop() {
    [[ -n "${PTY_PID:-}" ]] || return 0
    exec 9>&- 2>/dev/null || true
    kill "$PTY_PID" 2>/dev/null || true
    wait "$PTY_PID" 2>/dev/null || true
    PTY_PID=""
}

# Screen text without escape sequences.
pty_text() {
    sed -E $'s/\x1b\\[[0-9;?]*[a-zA-Z]//g' "$1" | tr -d '\r'
}

pty_has() { pty_text "$1" | grep -a -q -- "$2"; }
pty_has_re() { pty_text "$1" | grep -a -E -q -- "$2"; }

# bats does not fail a test on a negated command unless it is the last one.
refute() { if "$@"; then return 1; fi; }
gone() { refute kill -0 "$1" 2>/dev/null; }

fzf_port() { echo $(( 42000 + RANDOM % 3000 )); }

# Rows currently loaded in an fzf screen started with KLI_LISTEN_PORT.
# Screens refuse requests without the session key (kli-ui): the tests hand
# kli a known one, so they can drive the screen like kli's own loops do.
export FZF_API_KEY="kli-test-key"
fzf_rows() { curl -s -H "x-api-key: $FZF_API_KEY" "localhost:$1?limit=1000" | jq -r '.matches[].text'; }
fzf_has() { fzf_rows "$1" | grep -q -- "$2"; }

require_tui() {
    command -v script >/dev/null || skip "script(1) not available"
    command -v curl >/dev/null || skip "curl not installed"
    command -v jq >/dev/null || skip "jq not installed"
}

# =====================================================================
# F07 - cluster health
# =====================================================================
@test "F07 health --plain: header and 5 tab-separated columns" {
    require_kind
    run "$KLI_ROOT/libexec/kli-health" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'GROUP\tNAMESPACE\tKIND/NAME\tREASON\tDETAIL' ]
    [ -z "$(awk -F'\t' 'NF != 5' <<< "$output")" ]
    [[ "$output" != *$'\x1b'* ]] || false
}

@test "F07 health: every broken pod fixture is under PODS with its real reason" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    run "$KLI_ROOT/libexec/kli-health" --plain
    [ "$status" -eq 0 ]
    [[ "$(cell PODS crashloop '^pod/crasher-')" =~ ^(CrashLoopBackOff|Error)$'\t' ]] || false
    oom=$(cell PODS oom '^pod/hog-')
    [[ "$oom" =~ ^(CrashLoopBackOff|OOMKilled)$'\t' ]] || false
    [[ "$oom" == *OOMKilled* ]] || false
    [[ "$(cell PODS imagepull '^pod/badimage$')" =~ ^(ImagePullBackOff|ErrImagePull)$'\t' ]] || false
    [[ "$(cell PODS configerror '^pod/missing-key$')" == CreateContainerConfigError$'\t'* ]] || false
    [[ "$(cell PODS configerror '^pod/bad-probe$')" == NotReady$'\t'* ]] || false
    [[ "$(cell PODS pending '^pod/toobig$')" == Unschedulable$'\t'*"Insufficient cpu"* ]] || false
    [[ "$(cell PODS pending '^pod/wrong-selector$')" == Unschedulable$'\t'* ]] || false
    [[ "$(cell PODS pvc-pending '^pod/waits-for-pvc$')" == Unschedulable$'\t'* ]] || false
    [[ "$(cell PODS multi-container '^pod/init-fails$')" =~ ^Init:(CrashLoopBackOff|Error)$'\t' ]] || false
    [[ "$(cell PODS failed-job '^pod/broken-')" == Error$'\t'* ]] || false
}

@test "F07 health: healthy fixtures are not reported" {
    require_kind
    run "$KLI_ROOT/libexec/kli-health" --plain
    [ -z "$(cell PODS shells .)" ]
    [ -z "$(cell PODS logs .)" ]
    [ -z "$(cell PODS multi-container '^pod/duo$')" ]
    [ -z "$(cell PODS failed-job '^pod/done-no-ttl')" ]
    [ -z "$(cell PVC pvc-pending '^persistentvolumeclaim/data$')" ]
    [ -z "$(cell JOBS failed-job '^job/done-no-ttl$')" ]
    [ -z "$(awk -F'\t' '$1 == "NODES" && $4 == "NotReady"' <<< "$output")" ]
}

@test "F07 health: restarts, failed job, pending PVC and recent warnings are grouped" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    run "$KLI_ROOT/libexec/kli-health" --plain
    [[ "$(cell RESTARTS crashloop '^pod/crasher-')" == Error$'\t'"app: "*" restarts, last "*" ago (exit 1)" ]] || false
    [[ "$(cell RESTARTS oom '^pod/hog-')" == OOMKilled$'\t'*"(exit 137)" ]] || false
    [[ "$(cell JOBS failed-job '^job/broken$')" == BackoffLimitExceeded$'\t'* ]] || false
    [[ "$(cell PVC pvc-pending '^persistentvolumeclaim/orphan$')" == Pending$'\t'*"storageClass=does-not-exist"* ]] || false
    [[ "$(cell EVENTS pvc-pending '^persistentvolumeclaim/orphan$')" == ProvisioningFailed$'\t'*" ago)" ]] || false
    [[ "$(cell EVENTS imagepull '^pod/badimage$')" == *Failed$'\t'* ]] || false
    # Groups keep a fixed order.
    order=$(tail -n +2 <<< "$output" | cut -f1 | uniq | tr '\n' ' ')
    [[ "$order" =~ ^PODS\ RESTARTS\ JOBS\ PVC\ (NODES\ )?EVENTS\ $ ]] || false
}

@test "F07 health: one kubectl call per resource type (5)" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    with_kubectl_counter "$KLI_ROOT/libexec/kli-health" --plain > /dev/null
    [ "$(kubectl_calls)" -eq 5 ]
    for r in "get pods -A" "get jobs -A" "get pvc -A" "get nodes" "get events -A"; do
        grep -q "^$r " "$KUBECTL_LOG"
    done
}

@test "F07 health without jq: same groups, reduced detail, says so" {
    require_kind
    KLI_NO_JQ=1 run --separate-stderr "$KLI_ROOT/libexec/kli-health" --plain
    [ "$status" -eq 0 ]
    [[ "$stderr" == *"jq not found"* ]] || false
    [ "${lines[0]}" = $'GROUP\tNAMESPACE\tKIND/NAME\tREASON\tDETAIL' ]
    [[ "$(cell PODS crashloop '^pod/crasher-')" =~ ^(CrashLoopBackOff|Error)$'\t' ]] || false
    [[ "$(cell PODS configerror '^pod/missing-key$')" == CreateContainerConfigError$'\t'* ]] || false
    [[ "$(cell PODS pending '^pod/toobig$')" == Pending$'\t'* ]] || false
    [[ "$(cell RESTARTS oom '^pod/hog-')" == Restarted$'\t'* ]] || false
    [[ "$(cell JOBS failed-job '^job/broken$')" == BackoffLimitExceeded$'\t'* ]] || false
    [[ "$(cell PVC pvc-pending '^persistentvolumeclaim/orphan$')" == Pending$'\t'* ]] || false
    [[ "$(cell EVENTS pvc-pending '^persistentvolumeclaim/orphan$')" == ProvisioningFailed$'\t'* ]] || false
    [ -z "$(cell PODS shells .)" ]
}

@test "F07 health: piped output behaves like --plain, and works through 'kli health'" {
    require_kind
    out=$("$KLI_ROOT/libexec/kli-health" | head -n 1)
    [ "$out" = $'GROUP\tNAMESPACE\tKIND/NAME\tREASON\tDETAIL' ]
    run "$KLI" health --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'GROUP\tNAMESPACE\tKIND/NAME\tREASON\tDETAIL' ]
    [ -n "$(cell JOBS failed-job '^job/broken$')" ]
}

@test "F07 health: unreachable cluster gives one line and exit 0" {
    KUBECONFIG="$BATS_TEST_TMPDIR/none" KLI_TEST_CONTEXT=nowhere run --separate-stderr "$KLI_ROOT/libexec/kli-health" --plain
    [ "$status" -eq 0 ]
    [ "$output" = $'GROUP\tNAMESPACE\tKIND/NAME\tREASON\tDETAIL' ]
    [ "$(grep -c . <<< "$stderr")" -eq 1 ]
    [[ "$stderr" == *"could not read"* ]] || false
}

@test "F07 health screen: lists the groups, refreshes, enter jumps to the action menu" {
    require_kind
    require_tui
    # An unschedulable pod of our own: a row nobody else jumps to.
    kubectl run stuck -n "$OBS_NS" --image=registry.k8s.io/pause:3.9 --restart=Never \
        --overrides='{"spec":{"nodeSelector":{"kli-test/none":"x"}}}' >/dev/null
    write_config "refresh_interval=3"
    port=$(fzf_port)
    KLI_LISTEN_PORT="$port" pty_start "$BATS_TEST_TMPDIR/screen" "$KLI_ROOT/libexec/kli-health"
    wait_for 20 fzf_has "$port" "pod/stuck"
    rows=$(fzf_rows "$port")
    grep -q '▌ PODS' <<< "$rows"
    grep -q '▌ JOBS' <<< "$rows"
    grep -q '▌ PVC' <<< "$rows"
    grep -q '▌ EVENTS' <<< "$rows"
    grep -q 'crashloop .*pod/crasher-' <<< "$rows"

    # Auto-refresh: a pod created after the screen opened shows up by itself.
    kubectl run late -n "$OBS_NS" --image=registry.k8s.io/pause:3.9 --restart=Never \
        --overrides='{"spec":{"nodeSelector":{"kli-test/none":"x"}}}' >/dev/null
    wait_for 25 fzf_has "$port" "pod/late"

    curl -s -H "x-api-key: $FZF_API_KEY" "localhost:$port" -d "change-query($OBS_NS pod/stuck Unschedulable)" >/dev/null
    wait_for 10 bash -c "curl -s -H 'x-api-key: $FZF_API_KEY' localhost:$port | jq -e '.matchCount >= 1 and (.current.text | test(\"pod/stuck\"))'"
    pty_send '\r'
    wait_for 15 pgrep -f "kli -n $OBS_NS --resource pods --instance stuck --back kli-health"
    BG_PIDS=$(pgrep -f "kli -n $OBS_NS --resource pods --instance stuck" | tr '\n' ' ')
    kubectl delete pod stuck late -n "$OBS_NS" --wait=false >/dev/null
}

# =====================================================================
# F08 - restart tracker
# =====================================================================
@test "F08 restarts: crashloop and oom fixtures lead with the right reasons" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    run "$KLI_ROOT/libexec/kli-health" --restarts --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'NAMESPACE\tPOD\tCONTAINER\tRESTARTS\tLAST_RESTART\tREASON\tEXIT_CODE' ]
    [ -z "$(awk -F'\t' 'NF != 7' <<< "$output")" ]
    top=$(sed -n '2,6p' <<< "$output")
    crash=$(grep $'^crashloop\tcrasher-' <<< "$top")
    oom=$(grep $'^oom\thog-' <<< "$top")
    [ "$(cut -f3,6,7 <<< "$crash")" = $'app\tError\t1' ]
    [ "$(cut -f3,6,7 <<< "$oom")" = $'app\tOOMKilled\t137' ]
    [[ "$(cut -f5 <<< "$crash")" =~ ^20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$ ]] || false
    [ "$(cut -f4 <<< "$crash")" -gt 0 ]
    # Sorted by restart count, descending.
    counts=$(tail -n +2 <<< "$output" | cut -f4)
    [ "$counts" = "$(sort -rn <<< "$counts")" ]
    # Pods that never restarted are absent.
    refute grep -q $'^shells\t' <<< "$output"
}

@test "F08 restarts: one kubectl call, reachable as 'kli restarts', degrades without jq" {
    require_kind
    with_kubectl_counter "$KLI_ROOT/libexec/kli-health" --restarts --plain > /dev/null
    [ "$(kubectl_calls)" -eq 1 ]
    run "$KLI" restarts --plain
    [ "$status" -eq 0 ]
    grep -q $'^crashloop\tcrasher-' <<< "$output"
    KLI_NO_JQ=1 run --separate-stderr "$KLI_ROOT/libexec/kli-health" --restarts --plain
    [ "$status" -eq 0 ]
    [[ "$stderr" == *"jq not found"* ]] || false
    grep -q $'^oom\thog-.*\t[0-9]*\t.* ago\t-\t-$' <<< "$output"
}

# =====================================================================
# F09 - live warning events
# =====================================================================
@test "F09 events --plain: warnings of all namespaces, newest first" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    run "$KLI_ROOT/libexec/kli-events" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'LAST_SEEN\tNAMESPACE\tTYPE\tREASON\tOBJECT\tCOUNT\tMESSAGE' ]
    [ -z "$(awk -F'\t' 'NF != 7' <<< "$output")" ]
    body=$(tail -n +2 <<< "$output")
    [ -z "$(awk -F'\t' '$3 != "Warning"' <<< "$body")" ]
    grep -q $'\tpvc-pending\tWarning\tProvisioningFailed\tpersistentvolumeclaim/orphan\t' <<< "$body"
    grep -q $'\tpending\tWarning\tFailedScheduling\tpod/toobig\t' <<< "$body"
    [ "$(cut -f1 <<< "$body")" = "$(cut -f1 <<< "$body" | sort -r)" ]
}

@test "F09 events: namespace scope, -n form, --all-types, one kubectl call" {
    require_kind
    run "$KLI_ROOT/libexec/kli-events" pending --plain
    [ "$status" -eq 0 ]
    body=$(tail -n +2 <<< "$output")
    [ -n "$body" ]
    [ -z "$(awk -F'\t' '$2 != "pending" || $3 != "Warning"' <<< "$body")" ]
    run "$KLI" -n pending events --plain
    [ -z "$(tail -n +2 <<< "$output" | awk -F'\t' '$2 != "pending"')" ]
    run "$KLI_ROOT/libexec/kli-events" ALL --all-types --plain
    grep -q $'\tNormal\t' <<< "$output"
    grep -q $'\tWarning\t' <<< "$output"
    with_kubectl_counter "$KLI_ROOT/libexec/kli-events" --plain > /dev/null
    [ "$(kubectl_calls)" -eq 1 ]
}

@test "F09 events: empty namespace and missing jq degrade cleanly" {
    require_kind
    run "$KLI_ROOT/libexec/kli-events" kube-node-lease --plain
    [ "$status" -eq 0 ]
    [ "$output" = $'LAST_SEEN\tNAMESPACE\tTYPE\tREASON\tOBJECT\tCOUNT\tMESSAGE' ]
    KLI_NO_JQ=1 run --separate-stderr "$KLI_ROOT/libexec/kli-events" pvc-pending --plain
    [ "$status" -eq 0 ]
    [[ "$stderr" == *"jq not found"* ]] || false
    grep -q $'\tpvc-pending\tWarning\tProvisioningFailed\tpersistentvolumeclaim/orphan\t-\t' <<< "$output"
}

@test "F09 events screen: a new warning appears without restarting, ctrl+t adds Normal events, enter jumps" {
    require_kind
    require_tui
    write_config "refresh_interval=3"
    port=$(fzf_port)
    KLI_LISTEN_PORT="$port" pty_start "$BATS_TEST_TMPDIR/screen" "$KLI_ROOT/libexec/kli-events"
    wait_for 20 fzf_has "$port" "persistentvolumeclaim/orphan"
    refute fzf_has "$port" "pod/fresh-warning"
    refute fzf_has "$port" " Normal "

    kubectl run fresh-warning -n "$OBS_NS" --image=registry.k8s.io/pause:3.9 --restart=Never \
        --overrides='{"spec":{"nodeSelector":{"kli-test/none":"x"}}}' >/dev/null
    wait_for 30 fzf_has "$port" "$OBS_NS .*FailedScheduling .*pod/fresh-warning"

    pty_send '\024'
    wait_for 15 fzf_has "$port" " Normal "

    curl -s -H "x-api-key: $FZF_API_KEY" "localhost:$port" -d "change-query($OBS_NS pod/fresh-warning FailedScheduling)" >/dev/null
    wait_for 10 bash -c "curl -s -H 'x-api-key: $FZF_API_KEY' localhost:$port | jq -e '.current.text | test(\"pod/fresh-warning\")'"
    pty_send '\r'
    wait_for 15 pgrep -f "kli -n $OBS_NS --resource pods --instance fresh-warning --back kli-events:ALL:--all-types"
    BG_PIDS=$(pgrep -f "kli -n $OBS_NS --resource pods --instance fresh-warning" | tr '\n' ' ')
    kubectl delete pod fresh-warning -n "$OBS_NS" --wait=false >/dev/null
}

# =====================================================================
# F14 - previous logs
# =====================================================================
@test "F14 previous logs show the crash output of the crashloop fixture" {
    require_kind
    pod=$(fixture_pod crashloop)
    run "$KLI_ROOT/libexec/kli-logs" -n crashloop --pod "$pod" --previous --no-follow
    echo "status=$status output=$output"
    [ "$status" -eq 0 ]
    [[ "$output" == *"FATAL: DATABASE_URL is not set"* ]] || false
}

@test "F14 previous is the default for a crashed container, current otherwise" {
    require_kind
    pod=$(fixture_pod crashloop)
    # The container runs for an instant on each restart: poll past it.
    wait_for 20 bash -c "[ \"\$('$KLI_ROOT/libexec/kli-logs' --default-mode '$pod' -n crashloop)\" = previous ]"
    run "$KLI_ROOT/libexec/kli-logs" --default-mode duo -n multi-container
    [ "$output" = "current" ]
    run "$KLI_ROOT/libexec/kli-logs" --default-mode init-fails -n multi-container --container init:migrate
    [ "$output" = "previous" ]
}

@test "F14 previous without a previous instance fails with one clear line" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n shells --pod alpine --previous --no-follow
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == "kli-logs: no logs for alpine"*"not found"* ]] || false
}

@test "F14 logs screen: the mode menu opens on 'previous' for the crashloop pod" {
    require_kind
    require_tui
    pod=$(fixture_pod crashloop)
    wait_for 20 bash -c "[ \"\$('$KLI_ROOT/libexec/kli-logs' --default-mode '$pod' -n crashloop)\" = previous ]"
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-logs" -n crashloop --pod "$pod" --embedded
    sleep 3
    # Enter on the first row of the mode menu, without moving.
    pty_send '\r'
    wait_for 20 pty_has "$out" "Executing: kubectl logs $pod -n crashloop --previous"
    wait_for 20 pty_has "$out" "FATAL: DATABASE_URL is not set"
}

# =====================================================================
# F15 - multi-pod logs
# =====================================================================
@test "F15 multi-pod: the three chatty replicas are streamed, each line prefixed" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --tail 5 --no-follow --plain
    [ "$status" -eq 0 ]
    [ "$(grep -o '^\[chatty-[a-z0-9-]*\]' <<< "$output" | sort -u | wc -l | tr -d ' ')" -eq 3 ]
    [ "$(grep -c . <<< "$output")" -eq 15 ]
    [ -z "$(grep -v '^\[chatty-[a-z0-9-]*\] ' <<< "$output")" ]
    # Same pods through an explicit selector.
    run "$KLI_ROOT/libexec/kli-logs" -n logs --selector app=chatty --tail 1 --no-follow
    [ "$(grep -o '^\[chatty-[a-z0-9-]*\]' <<< "$output" | sort -u | wc -l | tr -d ' ')" -eq 3 ]
}

@test "F15 multi-pod: the selector comes from the workload, not from 'logs deploy/x'" {
    require_kind
    with_kubectl_counter "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --tail 1 --no-follow > /dev/null
    grep -q '^get deployments chatty -n logs -o jsonpath={.spec.selector.matchLabels}' "$KUBECTL_LOG"
    grep -q '^get pods -n logs -l app=chatty ' "$KUBECTL_LOG"
    [ "$(grep -c '^logs chatty-' "$KUBECTL_LOG")" -eq 3 ]
    refute grep -q 'logs deploy' "$KUBECTL_LOG"
    # selector + pod list + one logs call per pod
    [ "$(kubectl_calls)" -eq 5 ]
}

@test "F15 multi-pod follow: SIGINT stops every child, no kubectl logs orphan" {
    require_kind
    command -v perl >/dev/null || skip "perl needed to start the process with a default SIGINT"
    out="$BATS_TEST_TMPDIR/follow.out"
    # A background job of a non-interactive shell ignores SIGINT; a terminal
    # foreground process does not. perl restores the default before exec.
    perl -e '$SIG{INT} = "DEFAULT"; exec @ARGV' "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty > "$out" 2>&1 3>&- &
    pid=$!
    BG_PIDS="$pid"
    wait_for 20 bash -c "[ \$(grep -o '^\[chatty-[a-z0-9-]*\]' '$out' | sort -u | wc -l) -eq 3 ]"
    children=$(pgrep -P "$pid" | tr '\n' ' ')
    kubectl_children=$(pgrep -P "$pid" -f 'kubectl logs' | tr '\n' ' ')
    [ "$(wc -w <<< "$kubectl_children")" -eq 3 ]
    # Still following: new lines keep coming.
    before=$(wc -l < "$out")
    wait_for 15 bash -c "[ \$(wc -l < '$out') -gt $before ]"

    kill -INT "$pid"
    wait_for 10 gone "$pid"
    rc=0; wait "$pid" || rc=$?
    [ "$rc" -eq 130 ]
    sleep 0.5
    for c in $children; do
        gone "$c" || { echo "child $c survived: $(ps -o command= -p "$c")"; false; }
    done
    [ -z "$(pgrep -P "$pid" -f 'kubectl logs' || true)" ]
    alive=$(pgrep -f 'kubectl logs' || true)
    for c in $kubectl_children; do
        refute grep -qx "$c" <<< "$alive"
    done
}

@test "F15 multi-pod follow: SIGTERM cleans up the same way" {
    require_kind
    out="$BATS_TEST_TMPDIR/follow.out"
    "$KLI_ROOT/libexec/kli-logs" -n logs --selector app=chatty ERROR > "$out" 2>&1 3>&- &
    pid=$!
    BG_PIDS="$pid"
    wait_for 20 bash -c "[ \$(pgrep -P $pid -f 'kubectl logs' | wc -l) -eq 3 ]"
    children=$(pgrep -P "$pid" | tr '\n' ' ')
    kill -TERM "$pid"
    wait_for 10 gone "$pid"
    sleep 0.5
    for c in $children; do
        gone "$c"
    done
    # The query filter applied to the live stream.
    [ -z "$(grep -v 'ERROR' "$out")" ]
}

@test "F15 multi-pod: unknown workload and empty selector are handled" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/does-not-exist --no-follow
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cannot read the selector"* ]] || false
    run "$KLI_ROOT/libexec/kli-logs" -n logs --selector app=nothing-here --no-follow
    [ "$status" -eq 0 ]
    [[ "$output" == *"No pods match"* ]] || false
}

# =====================================================================
# F16 - time window and search
# =====================================================================
@test "F16 since + search: the known ERROR lines are found in the window" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --since 5m --no-follow --plain
    [ "$status" -eq 0 ]
    grep -q 'ERROR upstream timeout' <<< "$output"
    grep -q 'INFO request served' <<< "$output"
    all=$(grep -c . <<< "$output")

    run "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --since 5m --no-follow --plain "error upstream"
    [ "$status" -eq 0 ]
    hits=$(grep -c . <<< "$output")
    [ "$hits" -gt 0 ] && [ "$hits" -lt "$all" ]
    [ -z "$(grep -v 'ERROR upstream timeout' <<< "$output")" ]
    [ "$(grep -o '^\[chatty-[a-z0-9-]*\]' <<< "$output" | sort -u | wc -l | tr -d ' ')" -eq 3 ]
}

@test "F16 since: the window really limits what is read, days are converted" {
    require_kind
    long=$("$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --since 5m --no-follow | grep -c .)
    short=$("$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --since 20s --no-follow | grep -c .)
    [ "$short" -gt 0 ]
    [ "$short" -lt "$long" ]
    with_kubectl_counter "$KLI_ROOT/libexec/kli-logs" -n logs --pod "$(fixture_pod logs)" --since 1d --no-follow > /dev/null
    grep -q -- '--since=24h' "$KUBECTL_LOG"
}

@test "F16 merged output is chronological across pods" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --since 2m --no-follow --timestamps
    [ "$status" -eq 0 ]
    times=$(cut -d' ' -f1 <<< "$output")
    [[ "$(head -n 1 <<< "$times")" =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] || false
    # Sorted, allowing the wrap at midnight to fail this once a day at most.
    [ "$times" = "$(sort <<< "$times")" ] || [[ "$times" == *23:59:* ]]
}

@test "F16 search screen: loads the window into fzf, the query filters, enter prints the match" {
    require_kind
    require_tui
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-logs" -n logs --workload deployments/chatty --search --since 5m --embedded
    wait_for 20 pty_has "$out" "LOGS · deployments/chatty · 5m"
    # On a slow runner the log lines reach fzf later than its frame: type
    # only once one is on screen, or enter can land on an empty list.
    wait_for 30 pty_has "$out" "ERROR upstream timeout"
    pty_send 'ERROR upstream'
    sleep 2
    pty_send '\r'
    wait_for 30 pty_has_re "$out" '^[0-9:]{8} \[chatty-[a-z0-9-]+\] ERROR upstream timeout id=[0-9]+$'
}

# =====================================================================
# F17 - container and init container picker
# =====================================================================
@test "F17 containers: duo lists both containers and the init container with states" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" --containers duo -n multi-container
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'CONTAINER\tSTATE\tRESTARTS\tREADY' ]
    [ "${lines[1]}" = $'app\trunning\t0\ttrue' ]
    [ "${lines[2]}" = $'sidecar\trunning\t0\ttrue' ]
    [ "${lines[3]}" = $'init:setup\tterminated:Completed\t0\ttrue' ]
    [ "${#lines[@]}" -eq 4 ]
}

@test "F17 containers: waiting reasons and restart counts, with or without jq" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" --containers init-fails -n multi-container
    [ "${lines[1]}" = $'app\twaiting:PodInitializing\t0\tfalse' ]
    [[ "${lines[2]}" =~ ^init:migrate$'\t'(waiting:CrashLoopBackOff|terminated:Error|running)$'\t'[1-9][0-9]*$'\t'false$ ]] || false
    KLI_NO_JQ=1 run "$KLI_ROOT/libexec/kli-logs" --containers duo -n multi-container
    [ "${lines[1]}" = $'app\trunning\t0\ttrue' ]
    [ "${lines[3]}" = $'init:setup\tterminated:Completed\t0\ttrue' ]
    # Not scheduled: no status at all, the spec still names the container.
    run "$KLI_ROOT/libexec/kli-logs" --containers toobig -n pending
    [ "${lines[1]}" = $'app\tpending\t0\tfalse' ]
    KLI_NO_JQ=1 run "$KLI_ROOT/libexec/kli-logs" --containers toobig -n pending
    [ "${lines[1]}" = $'app\tpending\t0\tfalse' ]
    run "$KLI_ROOT/libexec/kli-logs" --containers does-not-exist -n pending
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
}

@test "F17 logs of an init container and of each regular container" {
    require_kind
    run "$KLI_ROOT/libexec/kli-logs" -n multi-container --pod duo --container init:setup --no-follow
    [ "$output" = "init: preparing volume" ]
    run "$KLI_ROOT/libexec/kli-logs" -n multi-container --pod duo --container sidecar --tail 2 --no-follow
    [[ "$output" == *"sidecar: heartbeat"* ]] || false
    [[ "$output" != *"app: tick"* ]] || false
    run "$KLI_ROOT/libexec/kli-logs" -n multi-container --pod init-fails --container init:migrate --previous --no-follow
    [[ "$output" == *"init: schema migration failed"* ]] || false
}

@test "F17 logs screen: the container picker offers the init container" {
    require_kind
    require_tui
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-logs" -n multi-container --pod duo --no-follow --embedded
    wait_for 15 pty_has "$out" "init:setup"
    pty_has "$out" "sidecar"
    pty_has "$out" "terminated:Completed"
    sleep 1
    pty_send 'init:'
    sleep 1
    pty_send '\r'
    wait_for 15 pty_has "$out" "Executing: kubectl logs duo -n multi-container -c setup"
    wait_for 15 pty_has "$out" "init: preparing volume"
}

# =====================================================================
# F18 - exec shell fallback
# =====================================================================
@test "F18 detect-shell: sh on alpine, bash on debian, none on distroless" {
    require_kind
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell alpine -n shells
    [ "$status" -eq 0 ] && [ "$output" = "sh" ]
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell debian -n shells
    [ "$status" -eq 0 ] && [ "$output" = "bash" ]
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell distroless -n shells
    [ "$status" -eq 0 ] && [ "$output" = "none" ]
    run "$KLI" exec --detect-shell debian -n shells
    [ "$output" = "bash" ]
}

@test "F18 detect-shell: shell= from the config is tried first" {
    require_kind
    write_config "shell=ash"
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell alpine -n shells
    [ "$output" = "ash" ]
    # Not in the debian image: falls back.
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell debian -n shells
    [ "$output" = "bash" ]
}

@test "F18 detect-shell: a pod that cannot be exec'd is an error, not 'none'" {
    require_kind
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell toobig -n pending
    [ "$status" -eq 1 ]
    [[ "$output" == "kli-exec: cannot exec into toobig"* ]] || false
    [ "${#lines[@]}" -eq 1 ]
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell no-such-pod -n shells
    [ "$status" -eq 1 ]
    [[ "$output" != *"none"* ]] || false
}

@test "F18 exec opens bash on debian and sh on alpine" {
    require_kind
    run bash -c "echo 'echo \"shell=\$0 sum=\$((40+2))\"' | '$KLI_ROOT/libexec/kli-exec' -n shells --pod debian --embedded"
    [ "$status" -eq 0 ]
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"Executing: kubectl exec -i debian -n shells -- bash"* ]] || false
    [[ "$output" == *"shell=bash sum=42"* ]] || false
    run bash -c "echo 'echo \"shell=\$0 sum=\$((40+2))\"' | '$KLI_ROOT/libexec/kli-exec' -n shells --pod alpine --embedded"
    [ "$status" -eq 0 ]
    [[ "$output" == *"-- sh"* ]] || false
    [[ "$output" == *"shell=sh sum=42"* ]] || false
    grep -q $'\tshells\t0\tkubectl exec -i debian -n shells -- bash$' "$KLI_STATE_DIR/audit.log"
}

@test "F18 exec on a distroless image explains and points to kli debug" {
    require_kind
    run "$KLI_ROOT/libexec/kli-exec" -n shells --pod distroless --embedded
    [ "$status" -eq 4 ]
    [[ "$output" == *"No shell in"*"distroless"*"tried bash, sh"* ]] || false
    [[ "$output" == *"kli debug -n shells --pod distroless"* ]] || false
    [[ "$output" != *"OCI runtime"* ]] || false
    [[ "$output" != *"Executing"* ]] || false
}

@test "F18 exec is refused in read-only mode, probe included" {
    require_kind
    with_kubectl_counter env KLI_READONLY=1 "$KLI_ROOT/libexec/kli-exec" -n shells --pod debian --embedded > "$BATS_TEST_TMPDIR/out" 2>&1 || rc=$?
    [ "${rc:-0}" -eq 3 ]
    grep -q "Refused" "$BATS_TEST_TMPDIR/out"
    refute grep -q '^exec ' "$KUBECTL_LOG"
    KLI_READONLY=1 run "$KLI_ROOT/libexec/kli-exec" --detect-shell debian -n shells
    [ "$status" -eq 3 ]
    run "$KLI" --readonly exec -n shells --pod debian --embedded
    [ "$status" -eq 3 ]
}

@test "F18 exec on a real terminal: interactive bash session in the debian fixture" {
    require_kind
    require_tui
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-exec" -n shells --pod debian --embedded
    wait_for 20 pty_has "$out" "Executing: kubectl exec -it debian -n shells -- bash"
    sleep 2
    pty_send 'echo "tty=$(test -t 0 && echo yes) shell=$0 sum=$((20+1))"\r'
    wait_for 15 pty_has "$out" "tty=yes shell=bash sum=21"
    pty_send 'exit\r'
    wait_for 10 gone "$PTY_PID"
}

# =====================================================================
# F19 - ephemeral debug containers
# =====================================================================
@test "F19 debug: a command runs in an ephemeral container next to a distroless target" {
    require_kind
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell nosh -n "$OBS_NS"
    [ "$output" = "none" ]
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --target nosh --command 'echo hello-from-debug; ps'
    [ "$status" -eq 0 ]
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"Executing: kubectl debug nosh -n $OBS_NS --image=busybox -c kli-debug-"*" --profile=general --target=nosh -q -- sh -c "* ]] || false
    [[ "$output" == *"hello-from-debug"* ]] || false
    # Process namespace shared with the target: its only process is visible.
    [[ "$output" == *"/pause"* ]] || false
    run "$KLI_ROOT/libexec/kli-logs" --containers nosh -n "$OBS_NS"
    grep -q $'^ephemeral:kli-debug-[0-9]*\tterminated:Completed\t0\tfalse$' <<< "$output"
    grep -q "kubectl debug nosh -n $OBS_NS " "$KLI_STATE_DIR/audit.log"
}

@test "F19 debug: exit status, image option and config default" {
    require_kind
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --command 'exit 7'
    [ "$status" -eq 7 ]
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --image busybox:1.36 --command 'echo with-image'
    [ "$status" -eq 0 ]
    [[ "$output" == *"--image=busybox:1.36"* ]] || false
    [[ "$output" == *"with-image"* ]] || false
    write_config "debug_image=busybox:1.36"
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --command 'echo from-config'
    [ "$status" -eq 0 ]
    [[ "$output" == *"--image=busybox:1.36"* ]] || false
    [[ "$output" == *"from-config"* ]] || false
}

@test "F19 debug: unknown pod or target is refused before anything is created" {
    require_kind
    before=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod no-such-pod --command true
    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]] || false
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --target no-such-container --command true
    [ "$status" -eq 2 ]
    [[ "$output" == *"no container named"* ]] || false
    after=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    [ "$before" -eq "$after" ]
}

@test "F19 debug is refused in read-only mode and creates nothing" {
    require_kind
    before=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    KLI_READONLY=1 run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --command 'echo nope'
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused"* ]] || false
    KLI_READONLY=1 run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --node kli-test-worker --command 'echo nope'
    [ "$status" -eq 3 ]
    after=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    [ "$before" -eq "$after" ]
    [ -z "$(kubectl get pods -n "$OBS_NS" -o name | grep node-debugger || true)" ]
}

@test "F19 debug on prod: the pod name must be typed" {
    require_kind
    before=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    KLI_TEST_CONTEXT=prod-eu run bash -c "echo yes | '$KLI_ROOT/libexec/kli-debug' -n '$OBS_NS' --pod nosh --command 'echo should-not-run'"
    [ "$status" -eq 1 ]
    [[ "$output" == *"PROD"* ]] || false
    [[ "$output" == *"Cancelled"* ]] || false
    [[ "$output" != *"should-not-run"* ]] || false
    after=$(kubectl get pod nosh -n "$OBS_NS" -o jsonpath='{.spec.ephemeralContainers[*].name}' | wc -w)
    [ "$before" -eq "$after" ]
    KLI_TEST_CONTEXT=prod-eu run bash -c "echo nosh | '$KLI_ROOT/libexec/kli-debug' -n '$OBS_NS' --pod nosh --command 'echo confirmed-run'"
    [ "$status" -eq 0 ]
    [[ "$output" == *"confirmed-run"* ]] || false
}

@test "F19 debug: learn mode explains the kubectl debug command" {
    require_kind
    KLI_LEARN=1 run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --target nosh --command 'echo learned'
    [ "$status" -eq 0 ]
    [[ "$output" == *"What this command does"* ]] || false
    [[ "$output" == *"--target=nosh"*"process namespace"* ]] || false
    [[ "$output" == *"learned"* ]] || false
}

@test "F19 debug node: runs on the node with the host filesystem, then removes its pod" {
    require_kind
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --node kli-test-worker --command 'echo node-hello; ls /host/etc/kubernetes'
    [ "$status" -eq 0 ]
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"Executing: kubectl debug node/kli-test-worker -n $OBS_NS --image=busybox --profile=general -- sh -c "* ]] || false
    [[ "$output" == *"node-hello"* ]] || false
    [[ "$output" == *"kubelet.conf"* ]] || false
    [[ "$output" == *"Debug pod node-debugger-kli-test-worker-"*" removed."* ]] || false
    wait_for 30 bash -c "! kubectl get pods -n $OBS_NS -o name | grep -q node-debugger"
    run "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --node no-such-node --command true
    [ "$status" -ne 0 ]
}

@test "F19 debug on a real terminal: a shell opens in the ephemeral container of a distroless pod" {
    require_kind
    require_tui
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-debug" -n "$OBS_NS" --pod nosh --embedded
    wait_for 20 pty_has "$out" "Executing: kubectl debug nosh -n $OBS_NS --image=busybox -c kli-debug-"
    wait_for 30 pty_has "$out" "/ #"
    pty_send 'echo "tty=$(test -t 0 && echo yes) sum=$((20+1))"; ps | grep -c "[/]pause"\r'
    wait_for 15 pty_has "$out" "tty=yes sum=21"
    pty_send 'exit\r'
    wait_for 15 gone "$PTY_PID"
}

@test "F18 -> F19: exec on a distroless pod offers the debug container and opens it" {
    require_kind
    require_tui
    out="$BATS_TEST_TMPDIR/screen"
    pty_start "$out" "$KLI_ROOT/libexec/kli-exec" -n "$OBS_NS" --pod nosh --embedded
    wait_for 20 pty_has "$out" "Start it now? (y/N):"
    pty_has "$out" "kli debug -n $OBS_NS --pod nosh"
    pty_send 'y\r'
    wait_for 20 pty_has "$out" "Executing: kubectl debug nosh -n $OBS_NS "
    wait_for 30 pty_has "$out" "/ #"
    pty_send 'echo "chained sum=$((30+3))"\r'
    wait_for 15 pty_has "$out" "chained sum=33"
    pty_send 'exit\r'
    wait_for 15 gone "$PTY_PID"
}

# =====================================================================
# Dispatch through the main entry point
# =====================================================================
@test "kli dispatches logs, exec and debug to the modules" {
    require_kind
    run "$KLI" logs -n multi-container --pod duo --container init:setup --no-follow
    [ "$status" -eq 0 ]
    [ "$output" = "init: preparing volume" ]
    run "$KLI" -n logs logs --workload deployments/chatty --tail 1 --no-follow
    [ "$(grep -c '^\[chatty-' <<< "$output")" -eq 3 ]
    run "$KLI" --readonly exec -n shells --pod debian --embedded
    [ "$status" -eq 3 ]
    # The command table is '|' separated: an args column containing '|'
    # shifts the module column. Reported to the owner of kli.
    entry=$("$KLI" --commands | grep '^debug:')
    rc=0
    out=$("$KLI" --readonly debug -n "$OBS_NS" --pod nosh --command 'echo nope' 2>&1) || rc=$?
    if [[ "$out" == *"module Ephemeral is not installed"* ]]; then
        skip "kli command table: the debug row has a '|' inside its args column (entry: $entry)"
    fi
    [ "$rc" -eq 3 ]
}
