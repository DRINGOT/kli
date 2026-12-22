#!/usr/bin/env bats
# kli-doctor against the kind fixtures: live collection + rule matching.

load ../lib/helpers

setup() {
    setup_kli_env
    DOCTOR="$KLI_ROOT/libexec/kli-doctor"
}

rules_of() { awk -F'\t' '$1 == "RULE" { print $2 }'; }
top_rule() { rules_of | head -n 1; }

# top TARGET NS: top rule id of a live diagnosis.
top() { "$DOCTOR" "$1" -n "$2" --plain | top_rule; }

# Real kubectl behind a counter, to assert the number of API round trips.
count_kubectl() {
    local real
    real=$(command -v kubectl)
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    KUBECTL_LOG="$BATS_TEST_TMPDIR/kubectl.log"
    : > "$KUBECTL_LOG"
    printf '#!/bin/bash\necho "$*" >> "%s"\nexec "%s" "$@"\n' "$KUBECTL_LOG" "$real" > "$BATS_TEST_TMPDIR/bin/kubectl"
    chmod +x "$BATS_TEST_TMPDIR/bin/kubectl"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "doctor kind: crashloop -> CrashLoopBackOff rule (via the deployment)" {
    require_kind
    run "$DOCTOR" deployments/crasher -n crashloop --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "TARGET"$'\t'"pods/crasher-"*$'\t'"crashloop" ]] || false
    [[ "${lines[1]}" == "RESOLVED"$'\t'"deployments/crasher"$'\t'"pods/crasher-"* ]] || false
    [ "$(echo "$output" | top_rule)" = "crashloopbackoff" ]
    echo "$output" | grep -q "resolved to its unhealthiest pod"
    echo "$output" | grep -Eq "^  kubectl logs crasher-[a-z0-9-]+ -n crashloop -c app --previous --tail=100$"
}

@test "doctor kind: imagepull -> image pull rule" {
    require_kind
    [[ "$(top pods/badimage imagepull)" == imagepull* ]] || false
}

@test "doctor kind: oom -> OOMKilled ranks above CrashLoopBackOff" {
    require_kind
    run "$DOCTOR" deployments/hog -n oom --plain
    [ "$(echo "$output" | top_rule)" = "oomkilled" ]
    echo "$output" | grep -q "last exit code 137"
}

@test "doctor kind: pending/toobig -> insufficient cpu" {
    require_kind
    [ "$(top pods/toobig pending)" = "unschedulable-insufficient-cpu" ]
}

@test "doctor kind: pending/wrong-selector -> node selector" {
    require_kind
    [ "$(top pods/wrong-selector pending)" = "unschedulable-node-selector" ]
}

@test "doctor kind: configerror/missing-key -> CreateContainerConfigError" {
    require_kind
    run "$DOCTOR" pods/missing-key -n configerror --plain
    [[ "$(echo "$output" | top_rule)" == createcontainerconfigerror* ]] || false
    echo "$output" | grep -q 'configmap "app-config" not found'
}

@test "doctor kind: configerror/bad-probe -> readiness probe" {
    require_kind
    [ "$(top pods/bad-probe configerror)" = "probe-readiness" ]
}

@test "doctor kind: pvc orphan -> PVC Pending" {
    require_kind
    run "$DOCTOR" pvc/orphan -n pvc-pending --plain
    [[ "${lines[0]}" == "TARGET"$'\t'"persistentvolumeclaims/orphan"$'\t'"pvc-pending" ]] || false
    [[ "$(echo "$output" | top_rule)" == pvc-pending* ]] || false
    echo "$output" | rules_of | grep -qx pvc-pending
    [[ "${lines[1]}" == *"PVC Pending"* ]] || false
}

@test "doctor kind: pod waits-for-pvc points at the pending PVC" {
    require_kind
    run "$DOCTOR" pods/waits-for-pvc -n pvc-pending --plain
    [ "$(echo "$output" | top_rule)" = "unschedulable-pvc-unbound" ]
    echo "$output" | grep -q "PVC orphan is Pending"
    echo "$output" | grep -qx "  kubectl describe pvc orphan -n pvc-pending"
}

@test "doctor kind: failed-job/broken -> BackoffLimitExceeded" {
    require_kind
    run "$DOCTOR" jobs/broken -n failed-job --plain
    [[ "${lines[0]}" == "TARGET"$'\t'"jobs/broken"$'\t'"failed-job" ]] || false
    [[ "${lines[1]}" == "RESOLVED"$'\t'"jobs/broken"$'\t'"pods/broken-"* ]] || false
    [ "$(echo "$output" | top_rule)" = "job-backofflimit" ]
}

@test "doctor kind: multi-container/init-fails -> init container failure" {
    require_kind
    run "$DOCTOR" pods/init-fails -n multi-container --plain
    [ "$(echo "$output" | top_rule)" = "init-container-failed" ]
    echo "$output" | grep -qx "  kubectl logs init-fails -n multi-container -c migrate --tail=100"
}

@test "doctor kind: healthy pod and healthy workload match no rule" {
    require_kind
    [ "$(top pods/duo multi-container)" = "none" ]
    [ "$(top deployments/web hpa)" = "none" ]
    [ "$(top jobs/done-no-ttl failed-job)" = "none" ]
}

@test "doctor kind: workload without pods says so" {
    require_kind
    run "$DOCTOR" deployments/parked -n idle --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "TARGET"$'\t'"deployments/parked"$'\t'"idle" ]] || false
    echo "$output" | grep -q "No pod found for deployments/parked"
}

@test "doctor kind: missing target is one clear line, exit 1" {
    require_kind
    run "$DOCTOR" pods/does-not-exist -n default --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == "kli-doctor: pods/does-not-exist not found in namespace default"* ]] || false
    run "$DOCTOR" statefulsets/nope -n default --plain
    [ "$status" -eq 1 ]
}

@test "doctor kind: --plain without target lists unhealthy objects" {
    require_kind
    run "$DOCTOR" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "KIND"$'\t'"NAMESPACE"$'\t'"NAME"$'\t'"STATUS" ]
    echo "$output" | grep -q "^pods"$'\t'"imagepull"$'\t'"badimage"$'\t'
    echo "$output" | grep -q "^pods"$'\t'"configerror"$'\t'"bad-probe"$'\t'"NotReady(0/1)$"
    echo "$output" | grep -qx "jobs"$'\t'"failed-job"$'\t'"broken"$'\t'"Failed"
    echo "$output" | grep -qx "persistentvolumeclaims"$'\t'"pvc-pending"$'\t'"orphan"$'\t'"Pending"
    if echo "$output" | grep -q $'\t'"duo"$'\t'; then false; fi
    if echo "$output" | grep -q $'\t'"done-no-ttl"; then false; fi
}

@test "doctor kind: live (jsonpath) and captured (jq) evidence give the same rules" {
    require_kind
    command -v jq >/dev/null || skip "jq not installed"
    local t ns live offline
    while read -r t ns; do
        live=$("$DOCTOR" "$t" -n "$ns" --plain | grep -E '^(TARGET|RULE)')
        offline=$("$DOCTOR" "$t" -n "$ns" --plain --capture "$BATS_TEST_TMPDIR/cap-${t##*/}" | grep -E '^(TARGET|RULE)')
        [ -n "$live" ]
        if [[ "$live" != "$offline" ]]; then
            printf 'mismatch for %s\nlive:\n%s\noffline:\n%s\n' "$t" "$live" "$offline"
            false
        fi
    done <<'TARGETS'
pods/badimage imagepull
pods/toobig pending
pods/missing-key configerror
pods/bad-probe configerror
pods/init-fails multi-container
pods/waits-for-pvc pvc-pending
pvc/orphan pvc-pending
jobs/broken failed-job
pods/duo multi-container
TARGETS
    [ -s "$BATS_TEST_TMPDIR/cap-badimage/pod.json" ]
    [ -s "$BATS_TEST_TMPDIR/cap-broken/job.json" ]
}

@test "doctor kind: works without jq on the live path" {
    require_kind
    mkdir -p "$BATS_TEST_TMPDIR/nojq"
    local tool
    for tool in bash kubectl awk sed grep sort cut head cat mktemp rm tr dirname readlink find date stat mkdir cp; do
        ln -s "$(command -v "$tool")" "$BATS_TEST_TMPDIR/nojq/$tool"
    done
    PATH="$BATS_TEST_TMPDIR/nojq" run "$DOCTOR" deployments/hog -n oom --plain
    [ "$status" -eq 0 ]
    [ "$(echo "$output" | top_rule)" = "oomkilled" ]
    PATH="$BATS_TEST_TMPDIR/nojq" run "$DOCTOR" --plain --from-dir "$KLI_ROOT/tests/unit/data/doctor/oom"
    [ "$status" -eq 2 ]
    [ "$output" = "kli-doctor: --from-dir requires jq" ]
}

@test "doctor kind: a pod diagnosis costs at most 4 kubectl calls" {
    require_kind
    export KLI_DOCTOR_GKE=0
    local pod n
    pod=$(kubectl get pods -n oom -o name | head -n 1); pod="${pod#pod/}"
    count_kubectl
    # Restarting container: pod, events, logs, previous logs.
    "$DOCTOR" "pods/$pod" -n oom --plain >/dev/null
    n=$(wc -l < "$KUBECTL_LOG" | tr -d ' ')
    [ "$n" -le 4 ] || { cat "$KUBECTL_LOG"; false; }
    # Pending on a claim: pod, events, namespace PVCs.
    : > "$KUBECTL_LOG"
    "$DOCTOR" pods/waits-for-pvc -n pvc-pending --plain >/dev/null
    n=$(wc -l < "$KUBECTL_LOG" | tr -d ' ')
    [ "$n" -eq 3 ] || { cat "$KUBECTL_LOG"; false; }
    # Never started: pod, events.
    : > "$KUBECTL_LOG"
    "$DOCTOR" pods/badimage -n imagepull --plain >/dev/null
    n=$(wc -l < "$KUBECTL_LOG" | tr -d ' ')
    [ "$n" -eq 2 ] || { cat "$KUBECTL_LOG"; false; }
}

@test "doctor kind: next command runs through kli_run and is audited" {
    require_kind
    run "$DOCTOR" --run "kubectl get pod badimage -n imagepull -o jsonpath='{.spec.containers[*].image}'"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Executing:"* ]] || false
    [[ "$output" == *"registry.invalid/kli/does-not-exist:v0"* ]] || false
    grep -q $'\t'"imagepull"$'\t'"0"$'\t'"kubectl get pod badimage -n imagepull" "$KLI_STATE_DIR/audit.log"
}

@test "doctor kind: read-only mode still diagnoses, refuses mutating next commands" {
    require_kind
    export KLI_READONLY=1
    [ "$(top pods/toobig pending)" = "unschedulable-insufficient-cpu" ]
    run "$DOCTOR" --run "kubectl delete pod toobig -n pending"
    [ "$status" -eq 3 ]
    kubectl get pod toobig -n pending >/dev/null
}

@test "doctor kind: reachable through the kli entry point" {
    require_kind
    run "$KLI" doctor pods/badimage -n imagepull --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "TARGET"$'\t'"pods/badimage"$'\t'"imagepull" ]] || false
    run "$KLI" -n pending doctor toobig --plain
    [ "$(echo "$output" | top_rule)" = "unschedulable-insufficient-cpu" ]
}
