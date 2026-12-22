#!/usr/bin/env bash
# bats helpers. Load with: load ../lib/helpers

# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

# Isolated config/state so tests never read or write the developer's own.
setup_kli_env() {
    export KLI_STATE_DIR="$BATS_TEST_TMPDIR/state"
    export KLI_CONFIG_DIR="$BATS_TEST_TMPDIR/config"
    mkdir -p "$KLI_STATE_DIR" "$KLI_CONFIG_DIR"
    unset KLI_READONLY KLI_LEARN KLI_TEST_CONTEXT
    # A developer machine may have a real, authenticated gcloud: keep the GKE
    # module off unless a test opts in through use_gcloud_stub.
    export KLI_GKE=off
    # The clock needs a real fzf to talk to.
    export KLI_NO_CLOCK=1
    # Assertions read English text; a French locale must not change that.
    export KLI_LANG=en
    unset LC_ALL LC_MESSAGES
    KLI="$KLI_ROOT/kli"
    export KLI
}

# Source the libraries for unit tests of pure functions.
load_kli_lib() {
    SCRIPT_DIR="$KLI_ROOT/libexec"
    # shellcheck source=libexec/kli-ui
    source "$KLI_ROOT/libexec/kli-ui"
}

require_kind() {
    command -v kubectl >/dev/null || skip "kubectl not installed"
    assert_kind_context 2>/dev/null || skip "kind test cluster not available (tests/kind/up.sh)"
    kubectl get ns default --request-timeout=5s >/dev/null 2>&1 || skip "kind test cluster unreachable"
}

# Put the fake gcloud first on PATH. Calls are logged to $GCLOUD_STUB_LOG.
use_gcloud_stub() {
    export PATH="$KLI_ROOT/tests/stubs:$PATH"
    export GCLOUD_STUB_LOG="$BATS_TEST_TMPDIR/gcloud.log"
    unset KLI_GKE
    : > "$GCLOUD_STUB_LOG"
}

write_config() {
    printf '%s\n' "$@" > "$KLI_CONFIG_DIR/config"
}

strip_ansi() {
    sed -E 's/\x1b\[[0-9;]*m//g'
}

# wait_for TIMEOUT_SECONDS CMD...: poll until CMD succeeds.
wait_for() {
    local timeout="$1" i=0
    shift
    until "$@" >/dev/null 2>&1; do
        i=$((i + 1))
        (( i >= timeout )) && return 1
        sleep 1
    done
}

# Replace fzf with the recording fake. Screens then run headless:
# $FZF_FAKE_DIR/call-N.stdin holds the rows, call-N.args the options.
use_fzf_fake() {
    export FZF_FAKE_DIR="$BATS_TEST_TMPDIR/fzf"
    export FZF_FAKE_ANSWERS="$BATS_TEST_TMPDIR/fzf-answers"
    mkdir -p "$FZF_FAKE_DIR"
    : > "$FZF_FAKE_ANSWERS"
    export PATH="$KLI_ROOT/tests/stubs/fzf:$PATH"
}

fzf_answer() {
    printf '%s\n' "$@" >> "$FZF_FAKE_ANSWERS"
}
