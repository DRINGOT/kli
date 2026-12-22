#!/usr/bin/env bash
# Deploy each built-in lab on the kind lab cluster, wait, and record what a
# learner sees first. Writes tests/unit/data/learn/lab-symptoms.tsv, which
# tests/lab-difficulty.sh reads (so the difficulty check runs offline).
#
# Usage: tests/lab-symptoms.sh [ID...]      (default: every built-in lab)
#
# Symptom, from the most to the least visible:
#   named   a pod or controller event names the cause: ErrImagePull,
#           CreateContainerConfigError, FailedScheduling, FailedMount,
#           FailedCreate, ProvisioningFailed..., or a Service shows
#           "Endpoints: <none>" in describe
#   crash   pods restart or stay unready: the cause is in logs or probes
#   empty   nothing runs and nothing complains (0 replicas, suspended...)
#   silent  everything is Running and Ready, no Warning event
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
LAB="$ROOT/libexec/kli-lab"
OUT="$ROOT/tests/unit/data/learn/lab-symptoms.tsv"
export KLI_LAB_KUBECONFIG="${KLI_LAB_KUBECONFIG:-$ROOT/tests/.kubeconfig-lab}"
WAIT="${SYMPTOM_WAIT:-40}"

ctx=$(KUBECONFIG="$KLI_LAB_KUBECONFIG" kubectl config current-context 2>/dev/null || true)
[[ "$ctx" == kind-* ]] || { echo "refused: lab kubeconfig context is '$ctx', not kind-*" >&2; exit 9; }
k() { KUBECONFIG="$KLI_LAB_KUBECONFIG" kubectl --context "$ctx" "$@"; }

T=$(mktemp -d "${TMPDIR:-/tmp}/kli-symptoms.XXXXXX")
trap 'rm -rf "$T"' EXIT
export KLI_STATE_DIR="$T/state" KLI_CONFIG_DIR="$T/config" KLI_LANG=en KLI_GKE=off KLI_NO_CLOCK=1
mkdir -p "$KLI_STATE_DIR" "$KLI_CONFIG_DIR"

classify() {
    local ns="$1" pods events
    # name phase ready waiting-reasons restarts
    pods=$(k -n "$ns" get pods -o go-template='{{range .items}}{{.metadata.name}} {{.status.phase}} {{range .status.conditions}}{{if eq .type "Ready"}}{{.status}}{{end}}{{end}} {{range .status.containerStatuses}}{{if .state.waiting}}{{.state.waiting.reason}},{{end}}{{.restartCount}},{{end}}{{range .status.initContainerStatuses}}{{if .state.waiting}}{{.state.waiting.reason}},{{end}}{{.restartCount}},{{end}}{{"\n"}}{{end}}' 2>/dev/null || true)
    events=$(k -n "$ns" get events --field-selector=type=Warning -o go-template='{{range .items}}{{.reason}}{{"\n"}}{{end}}' 2>/dev/null | sort -u | tr '\n' ' ' || true)
    # A selector Service without one ready address: describe shows <none>.
    local noep
    noep=$(k -n "$ns" get endpoints -o go-template='{{range .items}}{{.metadata.name}} {{if .subsets}}1{{else}}0{{end}}{{"\n"}}{{end}}' 2>/dev/null |
        awk '$2 == 0 { print $1 }' | while read -r svc; do
            [[ -n "$(k -n "$ns" get service "$svc" -o jsonpath='{.spec.selector}' 2>/dev/null)" ]] && echo "$svc"
        done || true)
    if [[ -n "$noep" ]]; then echo named; return; fi
    if [[ "$pods" =~ (ErrImagePull|ImagePullBackOff|InvalidImageName|CreateContainerConfigError|CreateContainerError) ]] ||
       [[ "$events" =~ (FailedScheduling|FailedMount|FailedAttachVolume|FailedCreate|ProvisioningFailed|FailedBinding|FailedCreatePodSandBox) ]]; then
        echo named; return
    fi
    if [[ "$pods" =~ (CrashLoopBackOff|RunContainerError|Error) ]] || [[ "$events" =~ (BackOff|Unhealthy|Killing|BackoffLimitExceeded|DeadlineExceeded|FailedPostStartHook) ]] ||
       printf '%s\n' "$pods" | awk 'NF && ($3 != "True" && $2 != "Succeeded") { bad = 1 } { n = split($4, r, ","); for (i = 1; i <= n; i++) if (r[i] ~ /^[0-9]+$/ && r[i] > 0) bad = 1 } END { exit !bad }'; then
        echo crash; return
    fi
    if [[ -z "$(printf '%s' "$pods" | tr -d '[:space:]')" ]]; then echo empty; return; fi
    echo silent
}

ids=("$@")
if (( ${#ids[@]} == 0 )); then
    for d in "$ROOT"/share/labs/*/; do ids+=("$(basename "$d")"); done
fi
mkdir -p "$(dirname "$OUT")"
[[ -f "$OUT" ]] || printf '# id<TAB>symptom, written by tests/lab-symptoms.sh\n' > "$OUT"

for id in "${ids[@]}"; do
    ns="lab-$id"
    if ! "$LAB" start "$id" > "$T/start.log" 2>&1; then
        echo "$id: start failed" >&2; "$LAB" reset >/dev/null 2>&1 || true; continue
    fi
    sleep "$WAIT"
    s=$(classify "$ns")
    "$LAB" reset >/dev/null 2>&1 || true
    # Replace this id's line, keep the others.
    { grep -v -E "^${id}	" "$OUT" || true; printf '%s\t%s\n' "$id" "$s"; } > "$T/out"
    { head -1 "$T/out"; tail -n +2 "$T/out" | LC_ALL=C sort; } > "$OUT"
    printf '%s\t%s\n' "$id" "$s"
done
