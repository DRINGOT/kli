#!/usr/bin/env bash
# Count kubectl invocations per screen, for the v0.2 baseline and the working
# tree. `kubectl config ...` calls are local (no API round trip) and counted
# separately.
# Usage: tests/perf/count-kubectl.sh [BASELINE_DIR]
#   BASELINE_DIR: a checkout of the version to compare against (optional).
set -uo pipefail
# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
assert_kind_context || exit 1

KUBECTL_REAL=$(command -v kubectl)
export KUBECTL_REAL
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export KLI_STATE_DIR="$WORK/state" KLI_CONFIG_DIR="$WORK/config" KLI_GKE=off
export PATH="$KLI_ROOT/tests/stubs/kubectl-count:$KLI_ROOT/tests/stubs/fzf:$PATH"
POD=$(kubectl get pods -n logs -o jsonpath='{.items[0].metadata.name}')

report() {
    local label="$1" log="$2" total api
    total=$(wc -l < "$log" | tr -d ' ')
    api=$(grep -cv '^config ' "$log")
    printf '%-44s %3s calls  (%s API, %s local config)\n' "$label" "$total" "$api" "$((total - api))"
}

# HOME -> explorer -> namespace -> get -> pods -> pod, plus the three previews
# fzf would have rendered on the way.
explorer_flow() {
    local dir="$1" log="$2"
    export KUBECTL_COUNT_LOG="$log" FZF_FAKE_DIR="$WORK/fzf" FZF_FAKE_ANSWERS="$WORK/answers"
    : > "$log"; rm -rf "$FZF_FAKE_DIR"; mkdir -p "$FZF_FAKE_DIR"
    printf '%s\n' "  COMMAND EXPLORER" "logs" "get            List" "pods" "$POD" "table" > "$FZF_FAKE_ANSWERS"
    "$dir/kli" < /dev/null > /dev/null 2>&1
    bash "$dir/kli-ns" --preview logs > /dev/null 2>&1
    bash "$dir/kli-engine" get pods '' logs > /dev/null 2>&1
    bash "$dir/kli-engine" preview pods "$POD" logs > /dev/null 2>&1
}

for dir in "${1:-}" "$KLI_ROOT"; do
    [[ -z "$dir" ]] && continue
    version=$(cat "$dir/VERSION" 2>/dev/null)
    echo "--- $dir (v$version)"
    rm -rf "$KLI_STATE_DIR"
    explorer_flow "$dir" "$WORK/explorer.log"
    report "HOME > explorer > pod preview (cold)" "$WORK/explorer.log"
    explorer_flow "$dir" "$WORK/explorer2.log"
    report "HOME > explorer > pod preview (warm cache)" "$WORK/explorer2.log"
    if [[ -x "$dir/kli-health" ]]; then
        export KUBECTL_COUNT_LOG="$WORK/health.log"; : > "$KUBECTL_COUNT_LOG"
        "$dir/kli-health" --plain > /dev/null 2>&1
        report "kli health --plain" "$WORK/health.log"
    else
        printf '%-44s %s\n' "kli health" "n/a (screen does not exist)"
    fi
done
