#!/usr/bin/env bats
# Platform slice: pure parsers and renderers. No cluster needed.

load ../lib/helpers

setup() {
    setup_kli_env
    DATA="$KLI_ROOT/tests/unit/data/platform"
    TAB=$(printf '\t')
    export KLI_SOURCE_ONLY=1
    # 2026-12-16T16:05:53Z, a Wednesday.
    export KLI_NOW=1797437153
}

# row FILE-OR-OUTPUT KEY... : prints the line whose leading fields equal the keys.
row() {
    local want
    want=$(printf '%s\t' "$@")
    printf '%s\n' "$output" | grep -F -- "${want%$TAB}$TAB"
}

# ------------------------------------------------------------------ F10 jobs

@test "jobs: cron_next handles plain numeric schedules" {
    source "$KLI_ROOT/libexec/kli-jobs"
    [ "$(jobs_cron_next '0 3 * * *')" = "2026-12-17T03:00:00Z" ]
    [ "$(jobs_cron_next '*/15 * * * *')" = "2026-12-16T16:15:00Z" ]
    [ "$(jobs_cron_next '5/20 * * * *')" = "2026-12-16T16:25:00Z" ]
    [ "$(jobs_cron_next '0 9 * * 1-5')" = "2026-12-17T09:00:00Z" ]
    [ "$(jobs_cron_next '30 8,20 * * *')" = "2026-12-16T20:30:00Z" ]
    [ "$(jobs_cron_next '0 0 1 1 *')" = "2027-01-01T00:00:00Z" ]
}

@test "jobs: cron_next is strictly after now and crosses leap years" {
    source "$KLI_ROOT/libexec/kli-jobs"
    # Exactly on a fire time: the next one, not the current minute.
    [ "$(jobs_cron_next '0 3 * * *' 1797476400)" = "2026-12-18T03:00:00Z" ]
    [ "$(jobs_cron_next '0 0 29 2 *')" = "2028-02-29T00:00:00Z" ]
}

@test "jobs: cron_next applies the day-of-month OR day-of-week rule" {
    source "$KLI_ROOT/libexec/kli-jobs"
    # Both restricted: the 13th OR any Friday. Friday Dec 18 comes first.
    [ "$(jobs_cron_next '0 0 13 * 5')" = "2026-12-18T00:00:00Z" ]
    # Day-of-month is a star form: AND, so only Fridays.
    [ "$(jobs_cron_next '0 0 */1 * 5')" = "2026-12-18T00:00:00Z" ]
    [ "$(jobs_cron_next '0 0 13 * *')" = "2027-01-13T00:00:00Z" ]
}

@test "jobs: cron_next refuses what it cannot compute instead of guessing" {
    source "$KLI_ROOT/libexec/kli-jobs"
    [ "$(jobs_cron_next '@daily')" = "-" ]
    [ "$(jobs_cron_next '0 0 * * MON')" = "-" ]
    [ "$(jobs_cron_next '0 0 * * 7')" = "-" ]
    [ "$(jobs_cron_next '0 0 ? * *')" = "-" ]
    [ "$(jobs_cron_next '61 * * * *')" = "-" ]
    [ "$(jobs_cron_next '0 0 31 2 *')" = "-" ]
    [ "$(jobs_cron_next '* * * *')" = "-" ]
    [ "$(jobs_cron_next '0 3 * * *' "$KLI_NOW" Europe/Paris)" = "-" ]
    [ "$(jobs_cron_next '0 3 * * *' "$KLI_NOW" Etc/UTC)" = "2026-12-17T03:00:00Z" ]
}

@test "jobs: manual job name is trimmed to 63 chars without a trailing separator" {
    source "$KLI_ROOT/libexec/kli-jobs"
    [ "$(jobs_manual_name nightly 1797437153)" = "nightly-manual-1797437153" ]
    long=$(printf 'a%.0s' $(seq 1 80))
    name=$(jobs_manual_name "$long" 1797437153)
    [ "${#name}" -eq 63 ]
    [[ "$name" == *-manual-1797437153 ]] || false
    # 45 chars are kept: a separator landing on the cut must go.
    name=$(jobs_manual_name "$(printf 'b%.0s' $(seq 1 44))-tail" 1797437153)
    [[ "$name" != *--manual-* ]] || false
    [ "$name" = "$(printf 'b%.0s' $(seq 1 44))-manual-1797437153" ]
}

@test "jobs: render shows status and duration of jobs" {
    source "$KLI_ROOT/libexec/kli-jobs"
    run jobs_render < "$DATA/jobs.tsv"
    [ "$status" -eq 0 ]
    [ "$(row Job batch broken)" = "Job${TAB}batch${TAB}broken${TAB}Failed${TAB}2026-12-16T16:05:53Z${TAB}10s${TAB}-${TAB}-${TAB}no${TAB}1" ]
    [ "$(row Job batch done | cut -f4,6)" = "Complete${TAB}2m9s" ]
    # Still running: duration counts up to now.
    [ "$(row Job batch running | cut -f4,6)" = "Running${TAB}1h5m" ]
}

@test "jobs: render derives a CronJob's last run and failed history from its jobs" {
    source "$KLI_ROOT/libexec/kli-jobs"
    run jobs_render < "$DATA/jobs.tsv"
    # Newest child (report-1002) failed after 5 minutes; 1 of 2 kept jobs failed.
    [ "$(row CronJob batch report)" = "CronJob${TAB}batch${TAB}report${TAB}Failed${TAB}2026-12-16T03:00:00Z${TAB}5m0s${TAB}0 3 * * *${TAB}2026-12-17T03:00:00Z${TAB}no${TAB}1/2" ]
}

@test "jobs: render shows no next run for suspended, zoned or named schedules" {
    source "$KLI_ROOT/libexec/kli-jobs"
    run jobs_render < "$DATA/jobs.tsv"
    [ "$(row CronJob batch paused | cut -f4,8,9)" = "NeverRun${TAB}-${TAB}yes" ]
    [ "$(row CronJob batch paris | cut -f7,8)" = "0 8 * * 1-5 (Europe/Paris)${TAB}-" ]
    [ "$(row CronJob batch named | cut -f8)" = "-" ]
}

# --------------------------------------------------------------- F11 storage

@test "storage: pending claim carries the provisioning failure reason" {
    source "$KLI_ROOT/libexec/kli-storage"
    run storage_render "$DATA/pvc.tsv" "$DATA/pvc-pods.tsv" "$DATA/pvc-events.tsv"
    [ "$status" -eq 0 ]
    # The Warning wins even though a Normal event came later.
    [ "$(row pvc-pending orphan)" = "pvc-pending${TAB}orphan${TAB}Pending${TAB}1Gi (requested)${TAB}does-not-exist${TAB}-${TAB}waits-for-pvc${TAB}ProvisioningFailed: storageclass.storage.k8s.io \"does-not-exist\" not found" ]
    [ "$(row idle unused-claim | cut -f8)" = "WaitForFirstConsumer: waiting for first consumer to be created before binding" ]
}

@test "storage: bound claim lists capacity, volume and every consumer pod" {
    source "$KLI_ROOT/libexec/kli-storage"
    run storage_render "$DATA/pvc.tsv" "$DATA/pvc-pods.tsv" "$DATA/pvc-events.tsv"
    [ "$(row pvc-pending data)" = "pvc-pending${TAB}data${TAB}Bound${TAB}64Mi${TAB}standard${TAB}pvc-157b0fe6${TAB}uses-data,uses-data-too${TAB}-" ]
    # Same claim name in another namespace must not inherit those pods.
    [ "$(row other data | cut -f7)" = "-" ]
}

@test "storage: render copes with no pods and no events" {
    source "$KLI_ROOT/libexec/kli-storage"
    : > "$BATS_TEST_TMPDIR/empty"
    run storage_render "$DATA/pvc.tsv" "$BATS_TEST_TMPDIR/empty" "$BATS_TEST_TMPDIR/empty"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 4 ]
    [ "$(row pvc-pending orphan | cut -f7,8)" = "-${TAB}-" ]
}

# ----------------------------------------------------------------- F12 certs

@test "certs: openssl enddate is parsed without date(1)" {
    source "$KLI_ROOT/libexec/kli-certs"
    [ "$(certs_enddate_epoch 'notAfter=Dec 21 16:05:53 2026 GMT')" = "1797869153" ]
    # Single-digit days are space padded by openssl.
    [ "$(certs_enddate_epoch 'notAfter=Dec  1 00:00:00 2026 GMT')" = "1796083200" ]
    [ "$(certs_enddate_epoch 'notAfter=Feb 29 23:59:59 2028 GMT')" = "1835481599" ]
    [ "$(certs_enddate_epoch 'notAfter=Jan  1 00:00:00 1970 GMT')" = "0" ]
}

@test "certs: garbage in, nothing out" {
    source "$KLI_ROOT/libexec/kli-certs"
    [ -z "$(certs_enddate_epoch '')" ]
    [ -z "$(certs_enddate_epoch 'unable to load certificate')" ]
    [ -z "$(certs_enddate_epoch 'notAfter=Foo 21 16:05:53 2026 GMT')" ]
}

@test "certs: rows are sorted by days left with a status per threshold" {
    source "$KLI_ROOT/libexec/kli-certs"
    run certs_rows <<EOF
Secret${TAB}b${TAB}ok${TAB}1900000000
Secret${TAB}c${TAB}bad${TAB}
Secret${TAB}a${TAB}soon${TAB}1797869153
Certificate${TAB}c${TAB}cm${TAB}1798646753
Secret${TAB}a${TAB}exp${TAB}1797437100
Secret${TAB}b${TAB}edge${TAB}1798646752
EOF
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "-1${TAB}EXPIRED${TAB}a${TAB}exp${TAB}Secret${TAB}2026-12-16T16:05:00Z" ]
    [ "${lines[1]}" = "5${TAB}CRITICAL${TAB}a${TAB}soon${TAB}Secret${TAB}2026-12-21T16:05:53Z" ]
    # One second short of 14 full days is still critical; 14 days is a warning.
    [ "${lines[2]}" = "13${TAB}CRITICAL${TAB}b${TAB}edge${TAB}Secret${TAB}2026-12-30T16:05:52Z" ]
    [ "${lines[3]}" = "14${TAB}WARN${TAB}c${TAB}cm${TAB}Certificate${TAB}2026-12-30T16:05:53Z" ]
    [ "${lines[4]}" = "1187${TAB}OK${TAB}b${TAB}ok${TAB}Secret${TAB}2030-03-17T17:46:40Z" ]
    [ "${lines[5]}" = "-${TAB}INVALID${TAB}c${TAB}bad${TAB}Secret${TAB}-" ]
}

@test "certs: cert-manager notAfter timestamps are converted" {
    source "$KLI_ROOT/libexec/kli-certs"
    run certs_scan_cm <<EOF
web${TAB}site-tls${TAB}2026-12-21T16:05:53Z
web${TAB}pending${TAB}
EOF
    [ "${lines[0]}" = "Certificate${TAB}web${TAB}site-tls${TAB}1797869153" ]
    [ "${lines[1]}" = "Certificate${TAB}web${TAB}pending${TAB}" ]
}

@test "certs: a real certificate is decoded and never leaks key material" {
    command -v openssl >/dev/null || skip "openssl not installed"
    source "$KLI_ROOT/libexec/kli-certs"
    unset KLI_NOW
    openssl req -x509 -newkey rsa:2048 -nodes -days 5 -subj "/CN=unit" \
        -keyout "$BATS_TEST_TMPDIR/k.pem" -out "$BATS_TEST_TMPDIR/c.pem" >/dev/null 2>&1
    b64=$(openssl base64 -A < "$BATS_TEST_TMPDIR/c.pem")
    run bash -c "source '$KLI_ROOT/libexec/kli-certs'; printf 'ns\tleaf\t%s\nns\tjunk\tbm90IGEgY2VydA==\nns\tempty\t\n' '$b64' | certs_scan_secrets | certs_rows"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" =~ ^[45]${TAB}CRITICAL${TAB}ns${TAB}leaf${TAB}Secret${TAB} ]] || false
    [[ "$output" == *"-${TAB}INVALID${TAB}ns${TAB}junk"* ]] || false
    [[ "$output" == *"-${TAB}INVALID${TAB}ns${TAB}empty"* ]] || false
    [[ "$output" != *"BEGIN"* ]] || false
    [[ "$output" != *"$b64"* ]] || false
}

# ------------------------------------------------------------------- F46 hpa

@test "hpa: current vs target for a resource metric" {
    source "$KLI_ROOT/libexec/kli-hpa"
    run hpa_render "$DATA/hpa.tsv" "$DATA/hpa-events.tsv"
    [ "$status" -eq 0 ]
    [ "$(row hpa web)" = "hpa${TAB}web${TAB}Deployment/web${TAB}cpu: 0%/60%${TAB}2${TAB}5${TAB}2${TAB}2${TAB}2026-12-16T16:05:53Z${TAB}Limited(TooFewReplicas)${TAB}SuccessfulRescale: New size: 2; reason: Current number of replicas below Spec.MinReplicas" ]
}

@test "hpa: missing metrics render as <unknown> and minReplicas defaults to 1" {
    source "$KLI_ROOT/libexec/kli-hpa"
    run hpa_render "$DATA/hpa.tsv" "$DATA/hpa-events.tsv"
    [ "$(row hpa nometrics | cut -f4,5,6,9,10,11)" = "cpu: <unknown>/80%, memory: <unknown>/500Mi${TAB}1${TAB}10${TAB}-${TAB}Inactive(FailedGetResourceMetric)${TAB}-" ]
}

@test "hpa: external and pods metrics, last event wins" {
    source "$KLI_ROOT/libexec/kli-hpa"
    run hpa_render "$DATA/hpa.tsv" "$DATA/hpa-events.tsv"
    [ "$(row shop queue | cut -f4,10)" = "queue_depth: 45/30, rps: 250m/100${TAB}OK" ]
    [[ "$(row shop queue | cut -f11)" == "SuccessfulRescale: New size: 20;"* ]] || false
}

# ------------------------------------------------------------------ F13 node

@test "node: conditions table, cordon flag and missing conditions" {
    source "$KLI_ROOT/libexec/kli-node"
    run node_conditions_render < "$DATA/nodes.tsv"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "node-a${TAB}True${TAB}False${TAB}False${TAB}False${TAB}no${TAB}v1.31.1" ]
    [ "${lines[1]}" = "node-b${TAB}True${TAB}True${TAB}False${TAB}False${TAB}yes${TAB}v1.31.1" ]
    [ "${lines[2]}" = "node-c${TAB}Unknown${TAB}Unknown${TAB}Unknown${TAB}Unknown${TAB}no${TAB}v1.30.4" ]
    [ "${lines[3]}" = "node-d${TAB}False${TAB}-${TAB}-${TAB}-${TAB}no${TAB}-" ]
}

@test "node: drain plan flags a PDB with zero allowed disruptions as BLOCKING" {
    source "$KLI_ROOT/libexec/kli-node"
    run node_drain_plan_render "$DATA/drain-pods.tsv" "$DATA/drain-pdbs.tsv"
    [ "$status" -eq 0 ]
    [ "$(row PDB BLOCKING pdb/guarded)" = "PDB${TAB}BLOCKING${TAB}pdb/guarded${TAB}allowed=0 healthy=2/2 pods=guarded-1" ]
    # Same labels in another namespace are not covered by that PDB.
    [[ "$(row PDB BLOCKING pdb/guarded)" != *guarded-x* ]] || false
    [ "$(row PDB OK shop/api | cut -f4)" = "allowed=1 healthy=3/2 pods=api-1" ]
}

@test "node: drain plan evaluates matchExpressions and the empty selector" {
    source "$KLI_ROOT/libexec/kli-node"
    run node_drain_plan_render "$DATA/drain-pods.tsv" "$DATA/drain-pdbs.tsv"
    [ "$(row PDB BLOCKING shop/data-tier | cut -f4)" = "allowed=0 healthy=1/1 pods=db-0" ]
    # {} selects every pod of the namespace; a missing status counts as 0 allowed.
    [ "$(row PDB BLOCKING open/everything | cut -f4)" = "allowed=0 healthy=?/? pods=free-1" ]
    # DoesNotExist / NotIn exclude both backend pods: the PDB is irrelevant here.
    [[ "$output" != *"shop/stable-backend"* ]] || false
    # No pod of this node, DaemonSet-only, null selector: not listed.
    [[ "$output" != *"shop/elsewhere"* ]] || false
    [[ "$output" != *"kube-system/proxy"* ]] || false
    [[ "$output" != *"default/no-selector"* ]] || false
}

@test "node: drain plan classifies pods like kubectl drain does" {
    source "$KLI_ROOT/libexec/kli-node"
    run node_drain_plan_render "$DATA/drain-pods.tsv" "$DATA/drain-pdbs.tsv"
    [ "$(row POD SKIP kube-system/kube-proxy-x | cut -f4)" = "DaemonSet (--ignore-daemonsets)" ]
    [ "$(row POD SKIP kube-system/etcd-cp | cut -f4)" = "static pod (mirror)" ]
    [ "$(row POD UNMANAGED default/bare | cut -f4)" = "no controller: drain refuses without --force" ]
    [ "$(row POD EVICT shop/api-1 | cut -f4)" = "owner=ReplicaSet; emptyDir data is lost" ]
    [ "$(row POD EVICT shop/migrate-abc | cut -f4)" = "completed pod (Succeeded)" ]
    [ "${lines[${#lines[@]}-1]}" = "SUMMARY${TAB}BLOCKED${TAB}-${TAB}evict=7 skip=2 unmanaged=1 blocking_pdbs=3" ]
}

@test "node: drain plan with no PDB at all is OK" {
    source "$KLI_ROOT/libexec/kli-node"
    : > "$BATS_TEST_TMPDIR/empty"
    run node_drain_plan_render "$DATA/drain-pods.tsv" "$BATS_TEST_TMPDIR/empty"
    [ "$status" -eq 0 ]
    [[ "$output" != *"PDB$TAB"* ]] || false
    [ "${lines[${#lines[@]}-1]}" = "SUMMARY${TAB}OK${TAB}-${TAB}evict=7 skip=2 unmanaged=1 blocking_pdbs=0" ]
}

@test "node: existing helpers still behave" {
    source "$KLI_ROOT/libexec/kli-node"
    [ "$(norm_cpu 8)" = "8000m" ]
    [ "$(norm_cpu 7910m)" = "7910m" ]
    [ "$(norm_mem_gi 8388608Ki)" = "8Gi" ]
}

# ----------------------------------------------------------- F44/F45 argo

@test "argo: a rollout with an empty status renders as Unknown without blanks" {
    source "$KLI_ROOT/libexec/kli-argo"
    run argo_rollouts_render < "$DATA/rollouts.tsv"
    [ "$status" -eq 0 ]
    [ "$(row rollouts canary-demo)" = "rollouts${TAB}canary-demo${TAB}Unknown${TAB}-/3${TAB}-${TAB}no${TAB}0/2${TAB}canary${TAB}-" ]
}

@test "argo: rollout step, weight, pause and abort state" {
    source "$KLI_ROOT/libexec/kli-argo"
    run argo_rollouts_render < "$DATA/rollouts.tsv"
    [ "$(row shop api)" = "shop${TAB}api${TAB}Paused${TAB}1/3${TAB}20%${TAB}yes (CanaryPauseStep)${TAB}2/2${TAB}canary${TAB}CanaryPauseStep" ]
    [ "$(row shop manual | cut -f3-7)" = "Progressing${TAB}2/4${TAB}50%${TAB}yes${TAB}1/1" ]
    [ "$(row shop web | cut -f3-5)" = "Degraded (aborted)${TAB}0/2${TAB}0%" ]
    [ "$(row shop bg | cut -f3-8)" = "Healthy${TAB}-${TAB}-${TAB}no${TAB}3/3${TAB}blueGreen" ]
}

@test "argo: applications list sync and health, Unknown when not reconciled" {
    source "$KLI_ROOT/libexec/kli-argo"
    run argo_apps_render < "$DATA/apps.tsv"
    [ "$status" -eq 0 ]
    [ "$(row argocd shop | cut -f3-5,8)" = "default${TAB}OutOfSync${TAB}Degraded${TAB}Failed" ]
    [ "$(row argocd blog | cut -f4-6)" = "Synced${TAB}Healthy${TAB}fedcba98" ]
    [ "$(row argocd fresh)" = "argocd${TAB}fresh${TAB}-${TAB}Unknown${TAB}Unknown${TAB}-${TAB}-${TAB}-" ]
}

# ------------------------------------------------------------------- F47 crd

@test "crd: instances render as plural/name, cluster-scoped namespace is -" {
    source "$KLI_ROOT/libexec/kli-crd"
    run crd_instances_render widgets < "$DATA/crd-instances.tsv"
    [ "${lines[0]}" = "-${TAB}widgets/cluster-wide${TAB}2026-12-16T16:05:54Z" ]
    [ "${lines[1]}" = "rollouts${TAB}widgets/canary-demo${TAB}2026-12-16T16:05:54Z" ]
}

@test "crd: managed prometheus status and target totals" {
    source "$KLI_ROOT/libexec/kli-crd"
    run gmp_render < "$DATA/gmp.tsv"
    [ "$status" -eq 0 ]
    [ "$(row PodMonitoring shop api)" = "PodMonitoring${TAB}shop${TAB}api${TAB}OK${TAB}3 active, 1 unhealthy" ]
    [ "$(row PodMonitoring shop broken | cut -f4,5)" = "ConfigError(InvalidSelector)${TAB}-" ]
    [ "$(row ClusterPodMonitoring - kubelet | cut -f4)" = "Unknown" ]
}

# -------------------------------------------------------------------- F20 pf

@test "pf: port spec validation" {
    source "$KLI_ROOT/libexec/kli-pf"
    pf_valid_ports 8080:80
    pf_valid_ports 8080
    ! pf_valid_ports "" || false
    ! pf_valid_ports "8080:" || false
    ! pf_valid_ports "abc:80" || false
    ! pf_valid_ports "8080:80:90" || false
    ! pf_valid_ports "8080:80; rm -rf /" || false
}

@test "pf: suggests the remote port when unprivileged and free, else a random one" {
    source "$KLI_ROOT/libexec/kli-pf"
    # Privileged remote port: never suggested locally.
    p=$(pf_suggest_local 80)
    [ "$p" -ge 40000 ]
    # Find a port nothing listens on, then expect it back unchanged.
    free=$(kli_free_port)
    [ "$(pf_suggest_local "$free")" = "$free" ]
}

@test "pf: list is empty with a header and prunes records of dead processes" {
    mkdir -p "$KLI_STATE_DIR/pf"
    printf 'pid=999999\nns=x\ntarget=pod/gone\nports=1:2\nmode=background\nstarted=2026-01-01T00:00:00Z\ncontext=c\n' \
        > "$KLI_STATE_DIR/pf/999999.pf"
    : > "$KLI_STATE_DIR/pf/999999.log"
    unset KLI_SOURCE_ONLY
    run "$KLI_ROOT/libexec/kli-pf" list --plain
    [ "$status" -eq 0 ]
    [ "$output" = "ID${TAB}NAMESPACE${TAB}TARGET${TAB}PORTS${TAB}MODE${TAB}STARTED${TAB}CONTEXT" ]
    [ ! -e "$KLI_STATE_DIR/pf/999999.pf" ]
    [ ! -e "$KLI_STATE_DIR/pf/999999.log" ]
}

@test "pf: a recycled PID that is not a port-forward is not trusted" {
    source "$KLI_ROOT/libexec/kli-pf"
    sleep 30 &
    pid=$!
    run pf_alive "$pid"
    kill "$pid" 2>/dev/null
    [ "$status" -ne 0 ]
    ! pf_alive "not-a-pid" || false
}

@test "pf: lists a live tracked forward and stop removes it" {
    mkdir -p "$KLI_STATE_DIR/pf" "$BATS_TEST_TMPDIR/bin"
    # Stand-in process whose command line looks like a forward.
    printf '#!/bin/bash\nsleep 60\n' > "$BATS_TEST_TMPDIR/bin/fake-port-forward"
    chmod +x "$BATS_TEST_TMPDIR/bin/fake-port-forward"
    "$BATS_TEST_TMPDIR/bin/fake-port-forward" 3>&- &
    pid=$!
    printf 'pid=%s\nns=shop\ntarget=svc/api\nports=8080:80\nmode=background\nstarted=2026-01-01T00:00:00Z\ncontext=kind-x\n' "$pid" \
        > "$KLI_STATE_DIR/pf/$pid.pf"
    unset KLI_SOURCE_ONLY
    run "$KLI_ROOT/libexec/kli-pf" list --plain
    [ "${lines[1]}" = "$pid${TAB}shop${TAB}svc/api${TAB}8080:80${TAB}background${TAB}2026-01-01T00:00:00Z${TAB}kind-x" ]
    run "$KLI_ROOT/libexec/kli-pf" stop "$pid"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Stopped svc/api"* ]] || false
    ! wait_for 1 kill -0 "$pid" || { sleep 1; ! kill -0 "$pid" 2>/dev/null; }
    [ ! -e "$KLI_STATE_DIR/pf/$pid.pf" ]
    run "$KLI_ROOT/libexec/kli-pf" stop "$pid"
    [ "$status" -eq 1 ]
}

@test "pf: bad usage exits 2 without touching the cluster" {
    unset KLI_SOURCE_ONLY
    run "$KLI_ROOT/libexec/kli-pf" start nopod -n x --ports 1:2
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-pf" start pod/x -n x --ports nope --background
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-pf" frobnicate
    [ "$status" -eq 2 ]
}

# ------------------------------------------------- read-only guard (no cluster)

@test "read-only: every mutating entry point refuses with exit 3 before any kubectl call" {
    unset KLI_SOURCE_ONLY
    export KLI_READONLY=1 KLI_TEST_CONTEXT=unit-ctx
    # A kubectl that fails the test if it is ever reached.
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/bash\necho "kubectl called: $*" >> "%s/kubectl.log"\nexit 1\n' "$BATS_TEST_TMPDIR" > "$BATS_TEST_TMPDIR/bin/kubectl"
    chmod +x "$BATS_TEST_TMPDIR/bin/kubectl"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH"

    for verb in trigger suspend resume; do
        run "$KLI_ROOT/libexec/kli-jobs" "$verb" cronjob/nightly -n batch --yes
        [ "$status" -eq 3 ]
        [[ "$output" == *"read-only"* ]] || false
    done
    for verb in cordon uncordon drain; do
        run "$KLI_ROOT/libexec/kli-node" "$verb" node-a --yes
        [ "$status" -eq 3 ]
        [[ "$output" == *"read-only"* ]] || false
    done
    for verb in promote pause abort retry; do
        run "$KLI_ROOT/libexec/kli-argo" rollouts "$verb" canary-demo -n rollouts --yes
        [ "$status" -eq 3 ]
        [[ "$output" == *"read-only"* ]] || false
    done
    run "$KLI_ROOT/libexec/kli-pf" start pod/x -n batch --ports 18080:80 --background
    [ "$status" -eq 3 ]
    [[ "$output" == *"read-only"* ]] || false
    [ ! -e "$BATS_TEST_TMPDIR/kubectl.log" ]
}

@test "read-only: a context listed in readonly_contexts is refused too" {
    unset KLI_SOURCE_ONLY
    write_config "readonly_contexts=*audit*"
    export KLI_TEST_CONTEXT=cluster-audit
    # kli_match_patterns globs its patterns against the cwd (kli-lib, reported):
    # run from an empty directory so "*audit*" cannot expand to a file name.
    run "$KLI_ROOT/libexec/kli-jobs" trigger cronjob/nightly -n batch --yes
    [ "$status" -eq 3 ]
    run "$KLI_ROOT/libexec/kli-node" drain node-a --yes
    [ "$status" -eq 3 ]
}

@test "usage errors exit 2" {
    unset KLI_SOURCE_ONLY
    export KLI_TEST_CONTEXT=unit-ctx
    run "$KLI_ROOT/libexec/kli-jobs" trigger cronjob/x
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-jobs" trigger job/x -n ns
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-jobs" frobnicate
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-node" cordon
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-argo" rollouts promote
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-argo" nonsense
    [ "$status" -eq 2 ]
}
