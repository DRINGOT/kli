#!/usr/bin/env bats
# Platform slice against the kind test cluster. Shared fixtures are read-only;
# every mutation happens on objects created here in t-platform-* namespaces.

load ../lib/helpers

ARGO_STUB_CRD="applications.argoproj.io"

kind_ready() {
    command -v kubectl >/dev/null && assert_kind_context 2>/dev/null && \
        kubectl get ns default --request-timeout=5s >/dev/null 2>&1
}

setup_file() {
    kind_ready || return 0
    kubectl apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Namespace
metadata: {name: t-platform-jobs}
---
apiVersion: v1
kind: Namespace
metadata: {name: t-platform-rollouts}
---
# Fires once a year: the tests trigger it by hand.
apiVersion: batch/v1
kind: CronJob
metadata: {name: tick, namespace: t-platform-jobs}
spec:
  schedule: "0 0 1 1 *"
  jobTemplate:
    spec:
      backoffLimit: 0
      template:
        spec:
          restartPolicy: Never
          containers:
            - name: job
              image: busybox:1.36
              command: ["sh", "-c", "echo tick"]
---
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata: {name: stepper, namespace: t-platform-rollouts}
spec:
  replicas: 2
  selector: {matchLabels: {app: stepper}}
  strategy:
    canary:
      steps:
        - setWeight: 20
        - pause: {}
        - setWeight: 60
  template:
    metadata: {labels: {app: stepper}}
    spec:
      containers:
        - name: app
          image: registry.k8s.io/pause:3.9
EOF
    # No controller runs: give the Rollout the status a controller would write.
    kubectl patch rollout stepper -n t-platform-rollouts --subresource=status --type=merge -p \
        '{"status":{"phase":"Paused","message":"CanaryPauseStep","currentStepIndex":1,"readyReplicas":2,"pauseConditions":[{"reason":"CanaryPauseStep","startTime":"2026-01-01T00:00:00Z"}],"canary":{"weights":{"canary":{"weight":20},"stable":{"weight":80}}}}}' >/dev/null
}

teardown_file() {
    kind_ready || return 0
    argo_stub_down
    kubectl uncordon kli-test-worker2 >/dev/null 2>&1
    kubectl delete ns t-platform-jobs t-platform-rollouts t-platform-argo --ignore-not-found --wait=false >/dev/null 2>&1
    return 0
}

setup() {
    setup_kli_env
    TAB=$(printf '\t')
}

teardown() {
    # Safety nets: must hold even when an assertion failed half-way.
    [ -d "$KLI_STATE_DIR/pf" ] && "$KLI_ROOT/libexec/kli-pf" stop all >/dev/null 2>&1
    [ -e "$BATS_TEST_TMPDIR/argo-stub" ] && argo_stub_down
    [ -e "$BATS_TEST_TMPDIR/cordoned" ] && kubectl uncordon kli-test-worker2 >/dev/null 2>&1
    return 0
}

argo_stub_down() {
    kubectl delete "$ARGO_STUB_CRD" --all -A --ignore-not-found --wait=false >/dev/null 2>&1
    kubectl delete crd "$ARGO_STUB_CRD" --ignore-not-found >/dev/null 2>&1
    return 0
}

row() {
    local want
    want=$(printf '%s\t' "$@")
    printf '%s\n' "$output" | grep -F -- "${want%$TAB}$TAB"
}

# PATH holding only the listed tools: proves a dependency is really optional.
restricted_path() {
    local bin="$BATS_TEST_TMPDIR/rbin" t p
    mkdir -p "$bin"
    for t in bash env kubectl awk sed sort cut cat tr grep head tail mkdir mktemp rm mv date dirname \
             readlink stat sleep ps kill wc seq less "$@"; do
        p=$(command -v "$t" 2>/dev/null) || continue
        [[ "$p" == /* ]] && ln -sf "$p" "$bin/$t"
    done
    printf '%s' "$bin"
}

# kubectl that can do everything except drain: the kind nodes are shared, so
# no code path of these tests may ever be able to evict their pods.
kubectl_without_drain() {
    local real
    real=$(command -v kubectl)
    mkdir -p "$BATS_TEST_TMPDIR/shim"
    cat > "$BATS_TEST_TMPDIR/shim/kubectl" <<EOF
#!/bin/bash
if [[ "\$1" == "drain" ]]; then
    echo "\$*" >> "$BATS_TEST_TMPDIR/drain-attempts.log"
    exit 99
fi
exec "$real" "\$@"
EOF
    chmod +x "$BATS_TEST_TMPDIR/shim/kubectl"
    PATH="$BATS_TEST_TMPDIR/shim:$PATH"
}

guarded_node() {
    kubectl get pods -n pdb -l app=guarded --field-selector status.phase=Running \
        -o jsonpath='{.items[0].spec.nodeName}'
}

# ------------------------------------------------------------------ F10 jobs

@test "F10 jobs: the failed job fixture shows as Failed" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "KIND${TAB}NAMESPACE${TAB}NAME${TAB}STATUS${TAB}LAST_RUN${TAB}DURATION${TAB}SCHEDULE${TAB}NEXT_RUN${TAB}SUSPENDED${TAB}FAILED" ]
    [ "$(row Job failed-job broken | cut -f4)" = "Failed" ]
    [ "$(row Job failed-job broken | cut -f10)" = "1" ]
    [[ "$(row Job failed-job broken | cut -f6)" =~ ^[0-9]+[smhd] ]] || false
    [ "$(row Job failed-job done-no-ttl | cut -f4)" = "Complete" ]
}

@test "F10 jobs: cronjob shows schedule, a computed next run and suspend state" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" --plain -n failed-job
    [ "$status" -eq 0 ]
    r=$(row CronJob failed-job nightly)
    [ "$(printf '%s' "$r" | cut -f7)" = "0 3 * * *" ]
    [[ "$(printf '%s' "$r" | cut -f8)" =~ ^20[0-9]{2}-[0-9]{2}-[0-9]{2}T03:00:00Z$ ]] || false
    [ "$(printf '%s' "$r" | cut -f9)" = "no" ]
    # -n scopes the listing.
    [[ "$output" != *"t-platform-jobs"* ]] || false
}

@test "F10 jobs: reachable through the kli dispatcher" {
    require_kind
    run "$KLI" jobs --plain
    [ "$status" -eq 0 ]
    [ "$(row Job failed-job broken | cut -f4)" = "Failed" ]
}

@test "F10 jobs: trigger declined on stdin creates nothing" {
    require_kind
    before=$(kubectl get jobs -n t-platform-jobs -o name | wc -l | tr -d ' ')
    run bash -c "echo n | '$KLI_ROOT/libexec/kli-jobs' trigger cronjob/tick -n t-platform-jobs"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cancelled"* ]] || false
    [ "$(kubectl get jobs -n t-platform-jobs -o name | wc -l | tr -d ' ')" = "$before" ]
}

@test "F10 jobs: trigger creates a Job from the CronJob and audits it" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" trigger cronjob/tick -n t-platform-jobs --yes
    [ "$status" -eq 0 ]
    [[ "$output" == *"Executing:"*"kubectl create job tick-manual-"*"--from=cronjob/tick -n t-platform-jobs"* ]] || false
    job=$(kubectl get jobs -n t-platform-jobs -o name | grep -m1 'job.batch/tick-manual-')
    [ -n "$job" ]
    [ "$(kubectl get "$job" -n t-platform-jobs -o jsonpath='{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name}')" = "CronJob/tick" ]
    grep -q "kubectl create job tick-manual-.* --from=cronjob/tick -n t-platform-jobs" "$KLI_STATE_DIR/audit.log"
    # The listing now attributes that run to the CronJob.
    run "$KLI_ROOT/libexec/kli-jobs" --plain -n t-platform-jobs
    [[ "$(row CronJob t-platform-jobs tick | cut -f10)" =~ ^[0-9]+/[1-9] ]] || false
    kubectl delete "$job" -n t-platform-jobs --wait=false >/dev/null
}

@test "F10 jobs: suspend and resume toggle .spec.suspend" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" suspend cronjob/tick -n t-platform-jobs --yes
    [ "$status" -eq 0 ]
    [ "$(kubectl get cronjob tick -n t-platform-jobs -o jsonpath='{.spec.suspend}')" = "true" ]
    run "$KLI_ROOT/libexec/kli-jobs" --plain -n t-platform-jobs
    [ "$(row CronJob t-platform-jobs tick | cut -f8,9)" = "-${TAB}yes" ]
    # Idempotent: a second suspend changes nothing and still succeeds.
    run "$KLI_ROOT/libexec/kli-jobs" suspend cronjob/tick -n t-platform-jobs --yes
    [ "$status" -eq 0 ]
    [[ "$output" == *"already suspended"* ]] || false
    run "$KLI_ROOT/libexec/kli-jobs" resume cronjob/tick -n t-platform-jobs --yes
    [ "$status" -eq 0 ]
    [ "$(kubectl get cronjob tick -n t-platform-jobs -o jsonpath='{.spec.suspend}')" = "false" ]
    grep -q 'kubectl patch cronjob tick -n t-platform-jobs' "$KLI_STATE_DIR/audit.log"
}

@test "F10 jobs: on prod --yes does not replace the typed-name confirmation" {
    require_kind
    export KLI_TEST_CONTEXT=acme-prod
    run bash -c "echo y | '$KLI_ROOT/libexec/kli-jobs' suspend cronjob/tick -n t-platform-jobs --yes"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Type the resource name (tick)"* ]] || false
    [ "$(kubectl get cronjob tick -n t-platform-jobs -o jsonpath='{.spec.suspend}')" != "true" ]
    run bash -c "echo tick | '$KLI_ROOT/libexec/kli-jobs' suspend cronjob/tick -n t-platform-jobs --yes"
    [ "$status" -eq 0 ]
    [ "$(kubectl get cronjob tick -n t-platform-jobs -o jsonpath='{.spec.suspend}')" = "true" ]
    run bash -c "echo tick | '$KLI_ROOT/libexec/kli-jobs' resume cronjob/tick -n t-platform-jobs"
    [ "$status" -eq 0 ]
}

@test "F10 jobs: read-only refuses trigger, suspend and resume" {
    require_kind
    export KLI_READONLY=1
    for verb in trigger suspend resume; do
        run "$KLI_ROOT/libexec/kli-jobs" "$verb" cronjob/tick -n t-platform-jobs --yes
        [ "$status" -eq 3 ]
    done
    [ "$(kubectl get cronjob tick -n t-platform-jobs -o jsonpath='{.spec.suspend}')" != "true" ]
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

@test "F10 jobs: unknown cronjob is one clear line" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" trigger cronjob/does-not-exist -n t-platform-jobs --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"CronJob does-not-exist not found"* ]] || false
    [[ "$output" != *"Error from server"* ]] || false
}

# --------------------------------------------------------------- F11 storage

@test "F11 storage: pending claim shows the event reason" {
    require_kind
    run "$KLI_ROOT/libexec/kli-storage" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${TAB}NAME${TAB}STATUS${TAB}CAPACITY${TAB}CLASS${TAB}VOLUME${TAB}PODS${TAB}REASON" ]
    r=$(row pvc-pending orphan)
    [ "$(printf '%s' "$r" | cut -f3,5,7)" = "Pending${TAB}does-not-exist${TAB}waits-for-pvc" ]
    [[ "$(printf '%s' "$r" | cut -f8)" == "ProvisioningFailed: "*"does-not-exist"*"not found"* ]] || false
}

@test "F11 storage: bound claim shows capacity, class, volume and mounting pod" {
    require_kind
    run "$KLI" storage --plain
    [ "$status" -eq 0 ]
    r=$(row pvc-pending data)
    [ "$(printf '%s' "$r" | cut -f3,4,5,7,8)" = "Bound${TAB}64Mi${TAB}standard${TAB}uses-data${TAB}-" ]
    [[ "$(printf '%s' "$r" | cut -f6)" == pvc-* ]] || false
}

# ----------------------------------------------------------------- F12 certs

@test "F12 certs: the expiring fixture is critical with about 5 days left" {
    require_kind
    command -v openssl >/dev/null || skip "openssl not installed"
    run "$KLI_ROOT/libexec/kli-certs" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "DAYS${TAB}STATUS${TAB}NAMESPACE${TAB}NAME${TAB}KIND${TAB}NOT_AFTER" ]
    soon=$(printf '%s\n' "$output" | grep "${TAB}cert-expiring${TAB}expiring-soon${TAB}")
    [[ "$soon" =~ ^[0-5]${TAB}CRITICAL${TAB} ]] || false
    ok=$(printf '%s\n' "$output" | grep "${TAB}cert-expiring${TAB}healthy${TAB}")
    [[ "$ok" =~ ^3[0-9]{2}${TAB}OK${TAB} ]] || false
    # Sorted by days left: the expiring one comes first.
    n_soon=$(printf '%s\n' "$output" | grep -n "${TAB}expiring-soon${TAB}" | cut -d: -f1)
    n_ok=$(printf '%s\n' "$output" | grep -n "${TAB}healthy${TAB}" | cut -d: -f1)
    [ "$n_soon" -lt "$n_ok" ]
    # No key or certificate material in the output, nothing persisted.
    [[ "$output" != *"BEGIN"* ]] || false
    [[ "$output" != *"LS0tLS1"* ]] || false
    ! grep -rq "LS0tLS1" "$KLI_STATE_DIR" 2>/dev/null || false
}

@test "F12 certs: red in the interactive list rows" {
    require_kind
    command -v openssl >/dev/null || skip "openssl not installed"
    run "$KLI_ROOT/libexec/kli-certs" --list
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep 'expiring-soon' | grep -q $'\033\[31m'
    ! printf '%s\n' "$output" | grep ' healthy ' | grep -q $'\033\[31m' || false
}

@test "F12 certs: without openssl, one clear line and exit 0" {
    require_kind
    PATH=$(restricted_path)
    run "$KLI_ROOT/libexec/kli-certs" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "kli-certs: openssl not found: TLS secrets cannot be inspected (install openssl to enable)." ]
    [ "${lines[1]}" = "DAYS${TAB}STATUS${TAB}NAMESPACE${TAB}NAME${TAB}KIND${TAB}NOT_AFTER" ]
    [ "${#lines[@]}" -eq 2 ]
}

# ------------------------------------------------------------------ F13 node

@test "F13 node: conditions for every node" {
    require_kind
    run "$KLI" nodes conditions --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NODE${TAB}READY${TAB}MEMORY_PRESSURE${TAB}DISK_PRESSURE${TAB}PID_PRESSURE${TAB}CORDONED${TAB}VERSION" ]
    for n in kli-test-control-plane kli-test-worker kli-test-worker2; do
        [[ "$(row "$n" | cut -f2-5)" == "True${TAB}False${TAB}False${TAB}False" ]] || false
    done
}

@test "F13 node: drain plan lists the blocking PDB of the guarded fixture" {
    require_kind
    node=$(guarded_node)
    [ -n "$node" ]
    run "$KLI_ROOT/libexec/kli-node" drain-plan "$node" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "TYPE${TAB}STATUS${TAB}OBJECT${TAB}DETAIL" ]
    [[ "$(row PDB BLOCKING pdb/guarded | cut -f4)" == "allowed=0 healthy="*" pods=guarded-"* ]] || false
    [[ "$output" == *"POD${TAB}EVICT${TAB}pdb/guarded-"* ]] || false
    [[ "$output" == *"POD${TAB}SKIP${TAB}kube-system/kube-proxy-"*"DaemonSet"* ]] || false
    [[ "${lines[${#lines[@]}-1]}" == "SUMMARY${TAB}BLOCKED${TAB}"*"blocking_pdbs="[1-9]* ]] || false
    # Planning is read-only: allowed even in read-only mode, and changes nothing.
    KLI_READONLY=1 run "$KLI_ROOT/libexec/kli-node" drain-plan "$node" --plain
    [ "$status" -eq 0 ]
    [ "$(kubectl get node "$node" -o jsonpath='{.spec.unschedulable}')" != "true" ]
}

@test "F13 node: drain warns about the PDB first and 'n' changes nothing" {
    require_kind
    kubectl_without_drain
    node=$(guarded_node)
    run bash -c "echo n | '$KLI_ROOT/libexec/kli-node' drain '$node'"
    [ "$status" -eq 1 ]
    out=$(printf '%s' "$output" | strip_ansi)
    [[ "$out" == *"BLOCKING  pdb/guarded"* ]] || false
    [[ "$out" == *"Blocking PodDisruptionBudget(s)"* ]] || false
    [[ "$out" == *"kubectl drain $node --ignore-daemonsets --delete-emptydir-data"* ]] || false
    [[ "$out" == *"Cancelled"* ]] || false
    # The warning comes before the question, and kubectl drain was never run.
    [[ "${out%%Drain $node\?*}" == *"Blocking PodDisruptionBudget(s)"* ]] || false
    [ ! -e "$BATS_TEST_TMPDIR/drain-attempts.log" ]
    [ "$(kubectl get node "$node" -o jsonpath='{.spec.unschedulable}')" != "true" ]
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

@test "F13 node: --yes never drains through a blocking PDB" {
    require_kind
    kubectl_without_drain
    node=$(guarded_node)
    run "$KLI_ROOT/libexec/kli-node" drain "$node" --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"Refusing a non-interactive drain"* ]] || false
    [ ! -e "$BATS_TEST_TMPDIR/drain-attempts.log" ]
    [ "$(kubectl get node "$node" -o jsonpath='{.spec.unschedulable}')" != "true" ]
}

@test "F13 node: cordon / uncordon round trip" {
    require_kind
    kubectl_without_drain
    touch "$BATS_TEST_TMPDIR/cordoned"
    run "$KLI_ROOT/libexec/kli-node" cordon kli-test-worker2 --yes
    [ "$status" -eq 0 ]
    [ "$(kubectl get node kli-test-worker2 -o jsonpath='{.spec.unschedulable}')" = "true" ]
    run "$KLI_ROOT/libexec/kli-node" conditions --plain
    [ "$(row kli-test-worker2 | cut -f6)" = "yes" ]
    run "$KLI_ROOT/libexec/kli-node" uncordon kli-test-worker2 --yes
    [ "$status" -eq 0 ]
    [ "$(kubectl get node kli-test-worker2 -o jsonpath='{.spec.unschedulable}')" != "true" ]
    rm -f "$BATS_TEST_TMPDIR/cordoned"
    grep -q "kubectl cordon kli-test-worker2" "$KLI_STATE_DIR/audit.log"
    grep -q "kubectl uncordon kli-test-worker2" "$KLI_STATE_DIR/audit.log"
    # Already schedulable: nothing to do, still a success.
    run "$KLI_ROOT/libexec/kli-node" uncordon kli-test-worker2 --yes
    [ "$status" -eq 0 ]
    [[ "$output" == *"already schedulable"* ]] || false
}

@test "F13 node: read-only refuses cordon, uncordon and drain" {
    require_kind
    kubectl_without_drain
    export KLI_READONLY=1
    for verb in cordon uncordon drain; do
        run "$KLI_ROOT/libexec/kli-node" "$verb" kli-test-worker2 --yes
        [ "$status" -eq 3 ]
    done
    [ "$(kubectl get node kli-test-worker2 -o jsonpath='{.spec.unschedulable}')" != "true" ]
}

@test "F13 node: unknown node is one clear line" {
    require_kind
    run "$KLI_ROOT/libexec/kli-node" drain-plan no-such-node --plain
    [ "$status" -eq 1 ]
    [[ "$output" == *"Node no-such-node not found"* ]] || false
}

# -------------------------------------------------------------------- F20 pf

@test "F20 pf: start two background forwards, list them, stop one" {
    require_kind
    pod=$(kubectl get pods -n logs --field-selector status.phase=Running -o name | head -n 1)
    [ -n "$pod" ]
    # Ports are not probed after start: connecting to a forward whose target
    # has no listener makes kubectl drop it.
    p1=$(( 20000 + RANDOM % 5000 )); p2=$(( p1 + 1 ))
    run "$KLI_ROOT/libexec/kli-pf" start "$pod" -n logs --ports "$p1:8080" --background
    [ "$status" -eq 0 ]
    [[ "$output" == *"kubectl port-forward $pod $p1:8080 -n logs"* ]] || false
    run "$KLI_ROOT/libexec/kli-pf" start deployment/chatty -n logs --ports "$p2:8080" --background
    [ "$status" -eq 0 ]

    run "$KLI" pf list --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "ID${TAB}NAMESPACE${TAB}TARGET${TAB}PORTS${TAB}MODE${TAB}STARTED${TAB}CONTEXT" ]
    [ "${#lines[@]}" -eq 3 ]
    id1=$(printf '%s\n' "$output" | awk -F'\t' -v p="$p1:8080" '$4==p {print $1}')
    id2=$(printf '%s\n' "$output" | awk -F'\t' -v p="$p2:8080" '$4==p {print $1}')
    [ -n "$id1" ] && [ -n "$id2" ]
    [[ "$(row "$id1")" == "$id1${TAB}logs${TAB}$pod${TAB}$p1:8080${TAB}background${TAB}"*"${TAB}kind-kli-test" ]] || false
    kill -0 "$id1"
    kill -0 "$id2"
    [[ "$(ps -p "$id1" -o command=)" == *"kubectl port-forward"* ]] || false
    grep -q "Forwarding from" "$KLI_STATE_DIR/pf/$id1.log"

    run "$KLI_ROOT/libexec/kli-pf" stop "$id1"
    [ "$status" -eq 0 ]
    wait_for 5 bash -c "! kill -0 $id1 2>/dev/null"
    kill -0 "$id2"
    run "$KLI_ROOT/libexec/kli-pf" list --plain
    [ "${#lines[@]}" -eq 2 ]
    [[ "$output" != *"$p1:8080"* ]] || false
    [[ "$output" == *"$p2:8080"* ]] || false

    run "$KLI_ROOT/libexec/kli-pf" stop all
    [ "$status" -eq 0 ]
    wait_for 5 bash -c "! kill -0 $id2 2>/dev/null"
    run "$KLI_ROOT/libexec/kli-pf" list --plain
    [ "${#lines[@]}" -eq 1 ]
    grep -q "kubectl port-forward $pod $p1:8080 -n logs" "$KLI_STATE_DIR/audit.log"
}

@test "F20 pf: a forward that dies outside kli is pruned from the list" {
    require_kind
    p1=$(( 26000 + RANDOM % 3000 ))
    run "$KLI_ROOT/libexec/kli-pf" start deployment/chatty -n logs --ports "$p1:8080" --background
    [ "$status" -eq 0 ]
    id=$(ls "$KLI_STATE_DIR/pf" | sed -n 's/\.pf$//p')
    kill "$id"
    wait_for 5 bash -c "! kill -0 $id 2>/dev/null"
    run "$KLI_ROOT/libexec/kli-pf" list --plain
    [ "${#lines[@]}" -eq 1 ]
    [ -z "$(ls "$KLI_STATE_DIR/pf")" ]
}

@test "F20 pf: suggests a port from the service spec when none is given" {
    require_kind
    run "$KLI_ROOT/libexec/kli-pf" start svc/lb-nowhere -n idle --background < /dev/null
    [ "$status" -eq 0 ]
    # Remote 80 is privileged: a random high local port is picked.
    [[ "$output" =~ kubectl\ port-forward\ svc/lb-nowhere\ [0-9]{5}:80\ -n\ idle ]] || false
}

@test "F20 pf: a bad target fails cleanly and leaves no record" {
    require_kind
    run "$KLI_ROOT/libexec/kli-pf" start pod/no-such-pod -n logs --ports 29999:80 --background
    [ "$status" -eq 1 ]
    [[ "$output" == *"Port-forward failed to start"* ]] || false
    [ -z "$(ls "$KLI_STATE_DIR/pf")" ]
    grep -q "$(printf '\t')1$(printf '\t')kubectl port-forward pod/no-such-pod" "$KLI_STATE_DIR/audit.log"
}

@test "F20 pf: read-only refuses to start a forward" {
    require_kind
    export KLI_READONLY=1
    run "$KLI_ROOT/libexec/kli-pf" start deployment/chatty -n logs --ports 29998:8080 --background
    [ "$status" -eq 3 ]
    [ ! -d "$KLI_STATE_DIR/pf" ] || [ -z "$(ls "$KLI_STATE_DIR/pf")" ]
}

# ------------------------------------------------------------ F44 argo apps

@test "F44 argo apps: no CRD means one clear line and no error" {
    require_kind
    kubectl get crd "$ARGO_STUB_CRD" >/dev/null 2>&1 && skip "an Application CRD is installed on this cluster"
    run "$KLI" argo --plain
    [ "$status" -eq 0 ]
    [ "$output" = "ArgoCD is not installed on this cluster (CRD applications.argoproj.io not found)." ]
}

@test "F44 argo apps: lists sync and health from a stub Application" {
    require_kind
    kubectl get crd "$ARGO_STUB_CRD" >/dev/null 2>&1 && skip "an Application CRD is already installed: not touching it"
    touch "$BATS_TEST_TMPDIR/argo-stub"
    kubectl apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Namespace
metadata: {name: t-platform-argo}
---
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: applications.argoproj.io}
spec:
  group: argoproj.io
  scope: Namespaced
  names: {kind: Application, listKind: ApplicationList, plural: applications, singular: application}
  versions:
    - name: v1alpha1
      served: true
      storage: true
      schema:
        openAPIV3Schema: {type: object, x-kubernetes-preserve-unknown-fields: true}
EOF
    kubectl wait --for=condition=Established "crd/$ARGO_STUB_CRD" --timeout=30s >/dev/null
    kubectl apply -f - >/dev/null <<'EOF'
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata: {name: shop, namespace: t-platform-argo}
spec:
  project: default
  source: {repoURL: "https://example.invalid/shop.git", path: deploy, targetRevision: main}
  destination: {server: "https://kubernetes.default.svc", namespace: shop}
status:
  sync: {status: OutOfSync, revision: 0123456789abcdef}
  health: {status: Degraded}
  operationState: {phase: Failed}
---
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata: {name: fresh, namespace: t-platform-argo}
spec:
  project: default
EOF
    run "$KLI_ROOT/libexec/kli-argo" apps --plain
    argo_stub_down
    rm -f "$BATS_TEST_TMPDIR/argo-stub"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${TAB}NAME${TAB}PROJECT${TAB}SYNC${TAB}HEALTH${TAB}REVISION${TAB}DEST_NS${TAB}LAST_OP" ]
    [ "$(row t-platform-argo shop)" = "t-platform-argo${TAB}shop${TAB}default${TAB}OutOfSync${TAB}Degraded${TAB}0123456789abcdef${TAB}shop${TAB}Failed" ]
    [ "$(row t-platform-argo fresh | cut -f4,5)" = "Unknown${TAB}Unknown" ]
}

# -------------------------------------------------------- F45 argo rollouts

@test "F45 rollouts: the fixture with an empty status is displayed" {
    require_kind
    run "$KLI" rollouts --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${TAB}NAME${TAB}STATUS${TAB}STEP${TAB}WEIGHT${TAB}PAUSED${TAB}READY${TAB}STRATEGY${TAB}MESSAGE" ]
    [ "$(row rollouts canary-demo)" = "rollouts${TAB}canary-demo${TAB}Unknown${TAB}-/3${TAB}-${TAB}no${TAB}0/2${TAB}canary${TAB}-" ]
}

@test "F45 rollouts: phase, step, canary weight and pause reason from a live status" {
    require_kind
    run "$KLI_ROOT/libexec/kli-argo" rollouts --plain
    [ "$status" -eq 0 ]
    [ "$(row t-platform-rollouts stepper | cut -f3-9)" = "Paused${TAB}1/3${TAB}20%${TAB}yes (CanaryPauseStep)${TAB}2/2${TAB}canary${TAB}CanaryPauseStep" ]
}

@test "F45 rollouts: without the kubectl plugin actions are refused with an install hint" {
    require_kind
    before=$(kubectl get rollout stepper -n t-platform-rollouts -o jsonpath='{.metadata.resourceVersion}')
    PATH=$(restricted_path)
    run "$KLI_ROOT/libexec/kli-argo" rollouts promote stepper -n t-platform-rollouts --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"kubectl argo rollouts"*"plugin (not installed)"* ]] || false
    [[ "$output" == *"argo-rollouts.readthedocs.io"* ]] || false
    [ "$(kubectl get rollout stepper -n t-platform-rollouts -o jsonpath='{.metadata.resourceVersion}')" = "$before" ]
    # The read-only view still works without the plugin (and without jq).
    run "$KLI_ROOT/libexec/kli-argo" rollouts --plain
    [ "$status" -eq 0 ]
    [ "$(row t-platform-rollouts stepper | cut -f3)" = "Paused" ]
}

@test "F45 rollouts: pause / promote / abort / retry through the plugin" {
    require_kind
    kubectl argo rollouts version >/dev/null 2>&1 || skip "kubectl argo rollouts plugin not installed"
    ro() { kubectl get rollout stepper -n t-platform-rollouts -o jsonpath="$1"; }

    run bash -c "echo n | '$KLI_ROOT/libexec/kli-argo' rollouts abort stepper -n t-platform-rollouts"
    [ "$status" -eq 1 ]
    [ "$(ro '{.status.abort}')" != "true" ]

    run "$KLI_ROOT/libexec/kli-argo" rollouts pause stepper -n t-platform-rollouts --yes
    [ "$status" -eq 0 ]
    [ "$(ro '{.spec.paused}')" = "true" ]

    run "$KLI_ROOT/libexec/kli-argo" rollouts promote stepper -n t-platform-rollouts --yes
    [ "$status" -eq 0 ]
    [ "$(ro '{.spec.paused}')" != "true" ]
    [ -z "$(ro '{.status.pauseConditions}')" ]

    run "$KLI_ROOT/libexec/kli-argo" rollouts abort stepper -n t-platform-rollouts --yes
    [ "$status" -eq 0 ]
    [ "$(ro '{.status.abort}')" = "true" ]
    run "$KLI_ROOT/libexec/kli-argo" rollouts --plain
    [[ "$(row t-platform-rollouts stepper | cut -f3)" == *"(aborted)" ]] || false

    run "$KLI_ROOT/libexec/kli-argo" rollouts retry stepper -n t-platform-rollouts --yes
    [ "$status" -eq 0 ]
    [ "$(ro '{.status.abort}')" != "true" ]

    for verb in pause promote abort; do
        grep -q "kubectl argo rollouts $verb stepper -n t-platform-rollouts" "$KLI_STATE_DIR/audit.log"
    done
    grep -q "kubectl argo rollouts retry rollout stepper -n t-platform-rollouts" "$KLI_STATE_DIR/audit.log"
}

@test "F45 rollouts: read-only refuses every action" {
    require_kind
    export KLI_READONLY=1
    for verb in promote pause abort retry; do
        run "$KLI_ROOT/libexec/kli-argo" rollouts "$verb" stepper -n t-platform-rollouts --yes
        [ "$status" -eq 3 ]
    done
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

# ------------------------------------------------------------------- F46 hpa

@test "F46 hpa: the fixture shows target, bounds and replicas" {
    require_kind
    run "$KLI" hpa --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${TAB}NAME${TAB}REFERENCE${TAB}METRICS${TAB}MIN${TAB}MAX${TAB}CURRENT${TAB}DESIRED${TAB}LAST_SCALE${TAB}STATE${TAB}LAST_EVENT" ]
    r=$(row hpa web)
    [ "$(printf '%s' "$r" | cut -f3,5,6)" = "Deployment/web${TAB}2${TAB}5" ]
    # Current value depends on metrics-server having scraped the pods yet.
    [[ "$(printf '%s' "$r" | cut -f4)" =~ ^cpu:\ (<unknown>|[0-9]+%)/60%$ ]] || false
    [[ "$(printf '%s' "$r" | cut -f7)" =~ ^[0-9]+$ ]] || false
    # Scaling events of that HPA surface in the last column.
    [[ "$(printf '%s' "$r" | cut -f11)" != "" ]] || false
}

# ------------------------------------------------------------------- F47 crd

@test "F47 crd: lists the Rollout CRD with its instance count" {
    require_kind
    run "$KLI" crd --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAME${TAB}GROUP${TAB}KIND${TAB}SCOPE${TAB}VERSION${TAB}INSTANCES" ]
    r=$(row rollouts.argoproj.io)
    [ "$(printf '%s' "$r" | cut -f2-5)" = "argoproj.io${TAB}Rollout${TAB}Namespaced${TAB}v1alpha1" ]
    want=$(kubectl get rollouts.argoproj.io -A -o name | wc -l | tr -d ' ')
    [ "$want" -ge 1 ]
    [ "$(printf '%s' "$r" | cut -f6)" = "$want" ]
}

@test "F47 crd: lists the instances of one CRD across namespaces" {
    require_kind
    run "$KLI_ROOT/libexec/kli-crd" --plain rollouts.argoproj.io
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${TAB}RESOURCE${TAB}CREATED" ]
    [[ "$output" == *"rollouts${TAB}rollouts/canary-demo${TAB}20"* ]] || false
    [[ "$output" == *"t-platform-rollouts${TAB}rollouts/stepper${TAB}20"* ]] || false
}

@test "F47 crd: unknown CRD is one clear line" {
    require_kind
    run "$KLI_ROOT/libexec/kli-crd" --plain widgets.example.invalid
    [ "$status" -eq 1 ]
    [[ "$output" == *"CRD 'widgets.example.invalid' not found"* ]] || false
}

@test "F47 gmp: hidden behind one line when Managed Prometheus is absent" {
    require_kind
    kubectl get crd podmonitorings.monitoring.googleapis.com >/dev/null 2>&1 && skip "GMP CRDs are installed"
    run "$KLI_ROOT/libexec/kli-crd" gmp --plain
    [ "$status" -eq 0 ]
    [ "$output" = "Managed Prometheus is not installed on this cluster (no monitoring.googleapis.com PodMonitoring CRDs)." ]
}

# -------------------------------------------------------- graceful degradation

@test "every plain screen works without jq, openssl-less tools aside" {
    require_kind
    PATH=$(restricted_path openssl)
    ! command -v jq >/dev/null || false
    for cmd in "kli-jobs --plain" "kli-storage --plain" "kli-certs --plain" "kli-hpa --plain" \
               "kli-argo rollouts --plain" "kli-crd --plain rollouts.argoproj.io" \
               "kli-node conditions --plain" "kli-pf list --plain"; do
        # shellcheck disable=SC2086
        run "$KLI_ROOT/libexec/"$cmd
        [ "$status" -eq 0 ]
        [ "${#lines[@]}" -ge 1 ]
        [[ "$output" != *"command not found"* ]] || false
    done
}

@test "list sub-modes used by fzf reload produce rows" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" --list
    [ "$status" -eq 0 ]
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"Job      failed-job"*"broken"*"Failed"* ]] || false
    run "$KLI_ROOT/libexec/kli-storage" --list
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"pvc-pending"*"orphan"*"Pending"*"ProvisioningFailed"* ]] || false
    run "$KLI_ROOT/libexec/kli-hpa" --list
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"hpa"*"web"*"Deployment/web"*"/60%"* ]] || false
    run "$KLI_ROOT/libexec/kli-argo" rollouts --list
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"rollouts"*"canary-demo"*"Unknown"* ]] || false
    run "$KLI_ROOT/libexec/kli-crd" --list
    [[ "$output" == *"rollouts.argoproj.io"*"Rollout"* ]] || false
    run "$KLI_ROOT/libexec/kli-node" --list
    [ "$status" -eq 0 ]
}

@test "previews render without errors" {
    require_kind
    run "$KLI_ROOT/libexec/kli-jobs" --preview CronJob failed-job nightly
    [ "$status" -eq 0 ]
    [[ "$output" == *"Schedule:  0 3 * * *"* ]] || false
    run "$KLI_ROOT/libexec/kli-storage" --preview pvc-pending orphan
    [[ "$output" == *"does-not-exist"* ]] || false
    run "$KLI_ROOT/libexec/kli-hpa" --preview hpa web
    [[ "$output" == *"Min replicas"* ]] || false
    run "$KLI_ROOT/libexec/kli-argo" rollouts --preview t-platform-rollouts stepper
    [[ "$output" == *'{"setWeight":20}'* ]] || false
    run "$KLI_ROOT/libexec/kli-crd" --instance-preview rollouts.argoproj.io rollouts rollouts/canary-demo
    [[ "$output" == *"spec:"* ]] || false
    run "$KLI_ROOT/libexec/kli-node" --preview kli-test-worker
    [ "$status" -eq 0 ]
    [[ "$(printf '%s' "$output" | strip_ansi)" == *"Conditions: Ready: True"* ]] || false
    if command -v openssl >/dev/null; then
        run "$KLI_ROOT/libexec/kli-certs" --preview cert-expiring expiring-soon Secret
        [[ "$output" == *"notAfter="* ]] || false
        [[ "$output" != *"PRIVATE KEY"* ]] || false
    fi
}
