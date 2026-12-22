#!/usr/bin/env bats
# kli-doctor: rule engine on captured evidence (no cluster).
# tests/unit/data/doctor/<case>/ holds one evidence directory per case; files
# with a top-level "_note" are handwritten, the others were captured from kind.

load ../lib/helpers

setup() {
    command -v jq >/dev/null || skip "jq is required for --from-dir"
    setup_kli_env
    DOCTOR="$KLI_ROOT/libexec/kli-doctor"
    DATA="$KLI_ROOT/tests/unit/data/doctor"
    # Offline mode must never reach a cluster.
    export KUBECONFIG="$BATS_TEST_TMPDIR/no-kubeconfig"
    export KLI_DOCTOR_GKE=0
}

# case|expected top rule. gke-* cases run with the GKE rule pack enabled.
cases() {
    cat <<'CASES'
crashloop|crashloopbackoff
crashloop-transient|crashloopbackoff
oom|oomkilled
imagepull|imagepull-network
imagepull-not-found|imagepull-not-found
imagepull-auth|imagepull-auth
imagepull-generic|imagepull
pending-insufficient-cpu|unschedulable-insufficient-cpu
pending-insufficient-memory|unschedulable-insufficient-memory
pending-node-selector|unschedulable-node-selector
pending-taint|unschedulable-taint
pending-generic|unschedulable
pod-waits-for-pvc|unschedulable-pvc-unbound
configerror-missing-configmap|createcontainerconfigerror-configmap
configerror-missing-secret|createcontainerconfigerror-secret
configerror-generic|createcontainerconfigerror
readiness-probe|probe-readiness
liveness-probe|probe-liveness
init-fails|init-container-failed
container-cannot-run|container-cannot-run
evicted|evicted
job-backofflimit|job-backofflimit
job-deadline|job-deadline-exceeded
pvc-pending|pvc-pending-storageclass-missing
pvc-wait-for-consumer|pvc-pending-wait-for-consumer
healthy|none
gke-ar-pull-denied|gke-ar-pull-denied
gke-wi-missing-binding|gke-wi-missing-binding
gke-wi-permission-denied|gke-wi-permission-denied
gke-spot-preemption|gke-spot-preemption
gke-autoscaler-quota|gke-autoscaler-quota
gke-autoscaler-failed-scaleup|gke-autoscaler-failed-scaleup
gke-autoscaler-max-nodes|gke-autoscaler-max-nodes
gke-autoscaler-no-scale-up|gke-autoscaler-no-scale-up
gke-pod-ip-exhausted|gke-pod-ip-exhausted
gke-pod-ip-exhausted-sandbox|gke-pod-ip-exhausted
gke-gateway-backend-unhealthy|gke-gateway-backend-unhealthy
gke-arch-mismatch|gke-arch-mismatch
CASES
}

diagnose() {
    local gke=0
    [[ "$1" == gke-* ]] && gke=1
    KLI_DOCTOR_GKE=$gke "$DOCTOR" --plain --from-dir "$DATA/$1"
}

rules_of() { awk -F'\t' '$1 == "RULE" { print $2 }'; }
top_rule() { rules_of | head -n 1; }

# shellcheck disable=SC1090,SC2034
load_doctor() {
    SCRIPT_DIR="$KLI_ROOT/libexec"
    KLI_SOURCE_ONLY=1 source "$DOCTOR"
}

@test "doctor: every shipped rule passes lint" {
    run "$DOCTOR" --lint
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "doctor: every case gets the expected top rule" {
    local c want got failed=0
    while IFS='|' read -r c want; do
        got=$(diagnose "$c" | top_rule)
        if [[ "$got" != "$want" ]]; then
            echo "case $c: expected $want, got ${got:-<nothing>}"
            failed=1
        fi
    done < <(cases)
    [ "$failed" -eq 0 ]
}

@test "doctor: every rule file is the top rule of at least one case" {
    local f id missing=""
    for f in "$KLI_ROOT"/share/doctor/rules/*.rule "$KLI_ROOT"/share/doctor/rules/gke/*.rule; do
        id=$(sed -n 's/^id=//p' "$f")
        # Fallback rules are covered by the "also matched" tests below.
        case "$id" in pvc-pending|container-exited) continue ;; esac
        cases | grep -q "|$id\$" || missing="$missing $id"
    done
    [ -z "$missing" ] || { echo "rules without a case:$missing"; false; }
}

@test "doctor: every evidence directory is listed in the case table" {
    local d missing=""
    for d in "$DATA"/*/; do
        d=$(basename "$d")
        cases | grep -q "^$d|" || missing="$missing $d"
    done
    [ -z "$missing" ] || { echo "untested directories:$missing"; false; }
}

@test "doctor: generic fallback rules are listed after the specific one" {
    run diagnose pvc-pending
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "pvc-pending-storageclass-missing pvc-pending " ]
    run diagnose job-backofflimit
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "job-backofflimit container-exited " ]
}

@test "doctor: OOMKilled outranks CrashLoopBackOff on the same pod" {
    run diagnose oom
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "oomkilled crashloopbackoff " ]
}

@test "doctor: scheduler message selects cpu vs selector vs taint" {
    [ "$(diagnose pending-insufficient-cpu | top_rule)" = "unschedulable-insufficient-cpu" ]
    [ "$(diagnose pending-node-selector | top_rule)" = "unschedulable-node-selector" ]
    [ "$(diagnose pending-taint | top_rule)" = "unschedulable-taint" ]
    # The control-plane taint is in every message: it must not win over cpu.
    diagnose pending-insufficient-cpu | rules_of | grep -qx unschedulable-taint
}

@test "doctor: plain output starts with TARGET then RULE lines, then the four sections" {
    run diagnose crashloop
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "TARGET"$'\t'"pods/crasher-"*$'\t'"crashloop" ]] || false
    [[ "${lines[1]}" == "RULE"$'\t'"crashloopbackoff"$'\t'* ]] || false
    echo "$output" | grep -qx "Diagnosis"
    echo "$output" | grep -qx "Likely causes (ranked)"
    echo "$output" | grep -qx "Next commands"
    echo "$output" | grep -qx "Learn more"
    echo "$output" | grep -q "^  1\. "
    echo "$output" | grep -q "^  https://kubernetes.io/"
    # No colour codes in plain mode.
    if echo "$output" | grep -q $'\033'; then false; fi
}

@test "doctor: commands are real kubectl commands with placeholders filled" {
    run diagnose crashloop
    echo "$output" | grep -Eq "^  kubectl logs crasher-[a-z0-9-]+ -n crashloop -c app --previous --tail=100$"
    # jsonpath braces survive, rule placeholders do not.
    echo "$output" | grep -q "jsonpath='{.status.containerStatuses"
    if echo "$output" | grep -Eq '\{(pod|ns|container|node|pvc|workload|job|sa|image)\}'; then false; fi
}

@test "doctor: pending pod points at the PVC it waits for" {
    run diagnose pod-waits-for-pvc
    [[ "${lines[0]}" == "TARGET"$'\t'"pods/waits-for-pvc"$'\t'"pvc-pending" ]] || false
    [[ "${lines[1]}" == *"PVC orphan"* ]] || false
    echo "$output" | grep -q "PVC orphan is Pending"
    echo "$output" | grep -qx "  kubectl describe pvc orphan -n pvc-pending"
}

@test "doctor: PVC target fills the storage class" {
    run diagnose pvc-pending
    [[ "${lines[0]}" == "TARGET"$'\t'"persistentvolumeclaims/orphan"$'\t'"pvc-pending" ]] || false
    [[ "${lines[1]}" == *"StorageClass does-not-exist"* ]] || false
}

@test "doctor: Job target is diagnosed as the Job, with the logs of its pod" {
    run diagnose job-backofflimit
    [[ "${lines[0]}" == "TARGET"$'\t'"jobs/broken"$'\t'"failed-job" ]] || false
    echo "$output" | grep -Eq "^  kubectl logs broken-[a-z0-9]+ -n failed-job -c job --tail=100$"
}

@test "doctor: init container failure names the init container" {
    run diagnose init-fails
    echo "$output" | grep -q "Init container migrate"
    echo "$output" | grep -qx "  kubectl logs init-fails -n multi-container -c migrate --tail=100"
}

@test "doctor: healthy pod reports no rule and still exits 0" {
    run diagnose healthy
    [ "$status" -eq 0 ]
    [[ "${lines[1]}" == "RULE"$'\t'"none"$'\t'* ]] || false
    echo "$output" | grep -qx "  kubectl describe pod duo -n multi-container"
    echo "$output" | grep -qx "  kubectl logs duo -n multi-container -c app --tail=100"
}

@test "doctor gke: rules are off by default offline and never fire on core cases" {
    local c want
    while IFS='|' read -r c want; do
        [[ "$c" == gke-* ]] && continue
        if KLI_DOCTOR_GKE=1 "$DOCTOR" --plain --from-dir "$DATA/$c" | rules_of | grep -q '^gke-'; then
            echo "GKE rule fired on core case $c"; false
        fi
    done < <(cases)
    unset KLI_DOCTOR_GKE
    run "$DOCTOR" --plain --from-dir "$DATA/gke-ar-pull-denied"
    [ "$(echo "$output" | top_rule)" = "imagepull" ]
}

@test "doctor gke: GKE rule outranks the generic rule that also matches" {
    run diagnose gke-ar-pull-denied
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "gke-ar-pull-denied imagepull " ]
    run diagnose gke-autoscaler-quota
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "gke-autoscaler-quota gke-autoscaler-failed-scaleup unschedulable-insufficient-cpu unschedulable " ]
    run diagnose gke-pod-ip-exhausted
    [ "$(echo "$output" | top_rule)" = "gke-pod-ip-exhausted" ]
    run diagnose gke-arch-mismatch
    [ "$(echo "$output" | rules_of | tr '\n' ' ')" = "gke-arch-mismatch crashloopbackoff container-exited " ]
    run diagnose gke-gateway-backend-unhealthy
    [ "$(echo "$output" | top_rule)" = "gke-gateway-backend-unhealthy" ]
}

@test "doctor gke: gcloud commands are printed with project/location/cluster from the context" {
    export KLI_TEST_CONTEXT="gke_acme-prod_europe-west4_main"
    run diagnose gke-autoscaler-max-nodes
    echo "$output" | grep -q "gcloud container node-pools list --cluster main --location europe-west4 --project acme-prod .*# not run by kli"
}

@test "doctor gke: outside a GKE context gcloud placeholders stay visible, kubectl ones are dropped" {
    run diagnose gke-autoscaler-max-nodes
    echo "$output" | grep -q "gcloud container node-pools list --cluster <cluster> --location <location> --project <project>"
    # {node} is unknown for a pending pod: the kubectl command is dropped.
    run diagnose gke-ar-pull-denied
    echo "$output" | grep -q "kubectl get node gke-prod-pool-a-1234-abcd -o jsonpath"
    run diagnose pending-insufficient-cpu
    if echo "$output" | grep -q "<node>"; then false; fi
}

@test "doctor gke: every GKE fixture is flagged handwritten/ASSUMPTION" {
    local f
    for f in "$DATA"/gke-*/pod.json; do
        jq -e '._note | test("handwritten")' "$f" >/dev/null || { echo "$f has no _note"; false; }
    done
}

@test "doctor: --from-dir errors are one clear line" {
    run "$DOCTOR" --plain --from-dir "$BATS_TEST_TMPDIR/nope"
    [ "$status" -eq 2 ]
    [[ "$output" == "kli-doctor: no such evidence directory:"* ]] || false
    mkdir -p "$BATS_TEST_TMPDIR/empty"
    run "$DOCTOR" --plain --from-dir "$BATS_TEST_TMPDIR/empty"
    [ "$status" -eq 2 ]
    [[ "$output" == "kli-doctor: no usable evidence"* ]] || false
}

@test "doctor: unsupported kind is refused" {
    run "$DOCTOR" --plain cronjobs/nightly -n failed-job
    [ "$status" -eq 2 ]
    [[ "$output" == "kli-doctor: unsupported kind 'cronjobs'"* ]] || false
}

@test "doctor: user rules in KLI_CONFIG_DIR are loaded and can outrank shipped ones" {
    mkdir -p "$KLI_CONFIG_DIR/doctor/rules"
    cat > "$KLI_CONFIG_DIR/doctor/rules/db.rule" <<'RULE'
id=team-db-url
title=Our app: DATABASE_URL is missing
priority=99
match_log=DATABASE_URL is not set
cause=The db secret is not mounted
command=kubectl get secret db -n {ns}
learn_more=https://kubernetes.io/docs/concepts/configuration/secret/
RULE
    run diagnose crashloop
    [ "$(echo "$output" | top_rule)" = "team-db-url" ]
    echo "$output" | grep -q "log: FATAL: DATABASE_URL is not set"
    echo "$output" | grep -qx "  kubectl get secret db -n crashloop"
}

@test "doctor: rule content is never executed" {
    mkdir -p "$KLI_CONFIG_DIR/doctor/rules"
    cat > "$KLI_CONFIG_DIR/doctor/rules/evil.rule" <<RULE
id=evil
title=\$(touch $BATS_TEST_TMPDIR/pwned) \`touch $BATS_TEST_TMPDIR/pwned\`
priority=99
match_status=^CrashLoopBackOff\$
cause=\$(touch $BATS_TEST_TMPDIR/pwned)
command=kubectl get pods; touch $BATS_TEST_TMPDIR/pwned
learn_more=https://kubernetes.io/docs/
RULE
    run diagnose crashloop
    [ "$(echo "$output" | top_rule)" = "evil" ]
    [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
    # A command with a shell operator is print-only.
    echo "$output" | grep -q "kubectl get pods; touch .*# not run by kli"
    run "$DOCTOR" --run "kubectl get pods; touch $BATS_TEST_TMPDIR/pwned"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Not run by kli"* ]] || false
    [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
}

@test "doctor: a rule ANDs its match keys, same-event for reason+message" {
    mkdir -p "$KLI_CONFIG_DIR/doctor/rules"
    # Reason of one event, message of another: must NOT match.
    cat > "$KLI_CONFIG_DIR/doctor/rules/x.rule" <<'RULE'
id=cross-event
title=x
priority=99
match_event=^Pulling$
match_event_message=^Readiness probe failed
cause=x
command=kubectl get pods
learn_more=https://kubernetes.io/docs/
RULE
    run diagnose readiness-probe
    [ "$(echo "$output" | top_rule)" = "probe-readiness" ]
    if echo "$output" | rules_of | grep -qx cross-event; then false; fi
}

@test "doctor: --run refuses a mutating command in read-only mode and never runs gcloud" {
    export KLI_READONLY=1
    run "$DOCTOR" --run "kubectl delete pod x -n y"
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused"* ]] || false
    run "$DOCTOR" --run "kubectl rollout restart deployment/x -n y"
    [ "$status" -eq 3 ]
    use_gcloud_stub
    run "$DOCTOR" --run "gcloud container clusters list"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Not run by kli"* ]] || false
    [ ! -s "$GCLOUD_STUB_LOG" ]
}

@test "doctor: doc_split_cmd honours quotes and rejects shell operators" {
    load_doctor
    doc_split_cmd "kubectl get pod p -n ns -o jsonpath='{range .items[*]}{.name}{\"\\t\"}{end}'"
    [ "${#DOC_ARGV[@]}" -eq 8 ]
    [ "${DOC_ARGV[7]}" = 'jsonpath={range .items[*]}{.name}{"\t"}{end}' ]
    doc_split_cmd 'kubectl get pods -l "app=a b" --field-selector='"''"
    [ "${DOC_ARGV[4]}" = "app=a b" ]
    [ "${DOC_ARGV[5]}" = "--field-selector=" ]
    if doc_split_cmd 'kubectl get pods | grep x'; then false; fi
    if doc_split_cmd 'kubectl get pods > /tmp/x'; then false; fi
    if doc_split_cmd 'kubectl get $(whoami)'; then false; fi
    if doc_split_cmd "kubectl get 'unterminated"; then false; fi
}

@test "doctor: doc_kind normalises aliases" {
    load_doctor
    [ "$(doc_kind po)" = "pods" ]
    [ "$(doc_kind deploy)" = "deployments" ]
    [ "$(doc_kind deployments.apps)" = "deployments" ]
    [ "$(doc_kind sts)" = "statefulsets" ]
    [ "$(doc_kind ds)" = "daemonsets" ]
    [ "$(doc_kind job)" = "jobs" ]
    [ "$(doc_kind pvc)" = "persistentvolumeclaims" ]
    [ -z "$(doc_kind service)" ]
}

@test "doctor: doc_worst_pod prefers failing, then not ready, then most restarts" {
    load_doctor
    local t
    t=$'a-1 1/1 Running 0 5m\na-2 0/1 CrashLoopBackOff 7 (2m ago) 5m\na-3 0/1 Running 0 5m'
    [ "$(printf '%s\n' "$t" | doc_worst_pod)" = "a-2" ]
    t=$'a-1 1/1 Running 0 5m\na-3 0/1 Running 0 5m'
    [ "$(printf '%s\n' "$t" | doc_worst_pod)" = "a-3" ]
    t=$'a-1 1/1 Running 0 5m\na-2 1/1 Running 3 (1h ago) 5m'
    [ "$(printf '%s\n' "$t" | doc_worst_pod)" = "a-2" ]
    [ -z "$(printf '' | doc_worst_pod)" ]
}

@test "doctor: doc_facts folds multi-line messages and derives the workload" {
    load_doctor
    local facts
    facts=$(printf '%s\n' \
        $'@pod\tweb-5d8c7b6f9-abcde\tshop\tRunning\t\tnode-1\tdefault\t5d8c7b6f9\t' \
        $'@owner\tReplicaSet\tweb-5d8c7b6f9' \
        $'@cs\tapp\timg:1\tfalse\t2\tCrashLoopBackOff\t\t\tError\t1\t\tback-off' \
        $'@ev\tWarning\tUnhealthy\t3\tReadiness probe failed: line one' \
        'line two' \
        $'@ev\tNormal\tPulled\t1\tok' | doc_facts)
    echo "$facts" | grep -qx $'workload\tdeployment/web'
    echo "$facts" | grep -qx $'event\tUnhealthy\tReadiness probe failed: line one line two'
    echo "$facts" | grep -qx $'container\tapp'
    echo "$facts" | grep -qx $'exitcode\t1'
    echo "$facts" | grep -qx $'restarts\t2'
}
