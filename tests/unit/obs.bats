#!/usr/bin/env bats
# Unit tests for the obs slice (health, events, logs, exec, debug): pure
# functions only, fed with JSON/text captured from the kind fixtures.

load ../lib/helpers

DATA="$BATS_TEST_DIRNAME/data/obs"
# One minute after the newest captured event (2026-12-16T16:36:21Z).
NOW=1797439020

setup() {
    setup_kli_env
    load_kli_lib
    export KLI_NOW="$NOW"
    KLI_SOURCE_ONLY=1
    source "$KLI_ROOT/libexec/kli-health"
    source "$KLI_ROOT/libexec/kli-events"
    source "$KLI_ROOT/libexec/kli-logs"
    source "$KLI_ROOT/libexec/kli-exec"
    source "$KLI_ROOT/libexec/kli-debug"
}

health() {
    health_rows_from_files "$DATA/pods.json" "$DATA/jobs.json" "$DATA/pvcs.json" "$DATA/nodes.json" "$DATA/events.json"
}

# bats does not fail a test on a negated command unless it is the last one.
refute() { if "$@"; then return 1; fi; }

# row GROUP NS OBJECT: prints REASON<TAB>DETAIL of the matching rows.
row() {
    awk -F'\t' -v g="$1" -v n="$2" -v o="$3" '$1 == g && $2 == n && $3 ~ o { print $4 "\t" $5 }'
}

@test "obs: modules parse under bash 3.2 syntax rules" {
    [ -x /bin/bash ] || skip "no /bin/bash"
    for f in kli-health kli-events kli-logs kli-exec kli-debug; do
        /bin/bash -n "$KLI_ROOT/libexec/$f"
    done
}

@test "obs: sourcing with KLI_SOURCE_ONLY has no side effect and keeps the flag" {
    [ "$KLI_SOURCE_ONLY" = "1" ]
    [ "$SCRIPT_DIR" = "$KLI_ROOT/libexec" ]
}

# --- shared helpers ---
@test "obs_dur_seconds: kubectl human durations" {
    [ "$(obs_dur_seconds 45s)" = "45" ]
    [ "$(obs_dur_seconds 3m41s)" = "221" ]
    [ "$(obs_dur_seconds 2h5m)" = "7500" ]
    [ "$(obs_dur_seconds 3d2h)" = "266400" ]
    [ "$(obs_dur_seconds 15m)" = "900" ]
    [ "$(obs_dur_seconds '<unknown>')" = "-1" ]
    [ "$(obs_dur_seconds '')" = "-1" ]
}

@test "obs_kind_resource: kinds the action menu can open" {
    [ "$(obs_kind_resource Pod)" = "pods" ]
    [ "$(obs_kind_resource pod)" = "pods" ]
    [ "$(obs_kind_resource Deployment)" = "deployments" ]
    [ "$(obs_kind_resource Job)" = "jobs" ]
    [ "$(obs_kind_resource PersistentVolumeClaim)" = "persistentvolumeclaims" ]
    [ "$(obs_kind_resource HorizontalPodAutoscaler)" = "horizontalpodautoscalers" ]
    [ "$(obs_kind_resource Ingress)" = "ingresses" ]
    [ "$(obs_kind_resource Node)" = "nodes" ]
    [ -z "$(obs_kind_resource ClusterRole)" ]
    [ -z "$(obs_kind_resource '')" ]
}

@test "obs_jump: refuses unknown kinds and namespace-less objects without exec" {
    run obs_jump default clusterrole/admin kli-health
    [ "$status" -eq 1 ]
    run obs_jump - pod/x kli-health
    [ "$status" -eq 1 ]
    run obs_jump default pod/ kli-health
    [ "$status" -eq 1 ]
}

# --- F07 health ---
@test "F07 health: pods show the real container reason, not the phase" {
    out=$(health)
    [[ "$(row PODS crashloop '^pod/crasher-' <<< "$out")" == CrashLoopBackOff$'\t'*"last exit: Error (code 1)"*"restarts: 10"* ]] || false
    [[ "$(row PODS oom '^pod/hog-' <<< "$out")" == CrashLoopBackOff$'\t'*"last exit: OOMKilled (code 137)"* ]] || false
    [[ "$(row PODS imagepull '^pod/badimage$' <<< "$out")" =~ ^(ImagePullBackOff|ErrImagePull)$'\t' ]] || false
    [[ "$(row PODS configerror '^pod/missing-key$' <<< "$out")" == CreateContainerConfigError$'\t'*'configmap "app-config" not found'* ]] || false
    [[ "$(row PODS configerror '^pod/bad-probe$' <<< "$out")" == NotReady$'\t'"0/1 containers ready (not ready: app)" ]] || false
    [[ "$(row PODS pending '^pod/toobig$' <<< "$out")" == Unschedulable$'\t'*"Insufficient cpu"* ]] || false
    [[ "$(row PODS pvc-pending '^pod/waits-for-pvc$' <<< "$out")" == Unschedulable$'\t'*"unbound immediate PersistentVolumeClaims"* ]] || false
    [[ "$(row PODS multi-container '^pod/init-fails$' <<< "$out")" == Init:CrashLoopBackOff$'\t'migrate* ]] || false
    [[ "$(row PODS failed-job '^pod/broken-' <<< "$out")" == Error$'\t'*"exit code 1"* ]] || false
}

@test "F07 health: healthy and completed pods are not listed" {
    out=$(health)
    [ -z "$(row PODS shells . <<< "$out")" ]
    [ -z "$(row PODS logs . <<< "$out")" ]
    [ -z "$(row PODS multi-container '^pod/duo$' <<< "$out")" ]
    [ -z "$(row PODS failed-job '^pod/done-no-ttl' <<< "$out")" ]
    [ -z "$(row PODS pvc-pending '^pod/uses-data$' <<< "$out")" ]
}

@test "F07 health: restarts of the last hour carry the last termination reason" {
    out=$(health)
    [[ "$(row RESTARTS crashloop '^pod/crasher-' <<< "$out")" == Error$'\t'"app: 10 restarts, last 4m ago (exit 1)" ]] || false
    [[ "$(row RESTARTS oom '^pod/hog-' <<< "$out")" == OOMKilled$'\t'"app: 10 restarts, last 4m ago (exit 137)" ]] || false
    [[ "$(row RESTARTS multi-container '^pod/init-fails$' <<< "$out")" == Error$'\t'"migrate: 10 restarts"* ]] || false
}

@test "F07 health: failed jobs, pending PVCs, unhealthy nodes" {
    out=$(health)
    [[ "$(row JOBS failed-job '^job/broken$' <<< "$out")" == BackoffLimitExceeded$'\t'* ]] || false
    [ -z "$(row JOBS failed-job '^job/done-no-ttl$' <<< "$out")" ]
    [[ "$(row PVC pvc-pending '^persistentvolumeclaim/orphan$' <<< "$out")" == Pending$'\t'"storageClass=does-not-exist request=1Gi"*"not found"* ]] || false
    [ -z "$(row PVC pvc-pending '^persistentvolumeclaim/data$' <<< "$out")" ]
    [[ "$(row NODES - '^node/node-notready$' <<< "$out")" == NotReady$'\t'"Kubelet stopped posting node status." ]] || false
    nodes=$(row NODES - '^node/node-pressure$' <<< "$out" | cut -f1 | sort | tr '\n' ' ')
    [ "$nodes" = "MemoryPressure SchedulingDisabled " ]
    [ -z "$(row NODES - '^node/node-ok$' <<< "$out")" ]
}

@test "F07 health: only Warning events of the last 15 minutes, deduplicated" {
    out=$(health)
    [[ "$(row EVENTS crashloop '^pod/crasher-' <<< "$out")" == BackOff$'\t'*"(x29, 39s ago)" ]] || false
    [[ "$(row EVENTS pending '^pod/toobig$' <<< "$out")" == FailedScheduling$'\t'*"5m ago)" ]] || false
    # 30 minutes old in the capture.
    [ -z "$(row EVENTS failed-job '^job/broken$' <<< "$out")" ]
    # badimage has three "Failed" events: one row, counts summed over the recent ones.
    [ "$(row EVENTS imagepull '^pod/badimage$' <<< "$out" | wc -l | tr -d ' ')" = "1" ]
    [[ "$(row EVENTS imagepull '^pod/badimage$' <<< "$out")" == Failed$'\t'*"(x131, "* ]] || false
}

@test "F07 health: groups come out in a fixed order, 5 columns each" {
    out=$(health)
    [ "$(cut -f1 <<< "$out" | uniq | tr '\n' ' ')" = "PODS RESTARTS JOBS PVC NODES EVENTS " ]
    [ -z "$(awk -F'\t' 'NF != 5' <<< "$out")" ]
}

@test "F07 health: time windows follow the clock" {
    # A day later nothing is recent any more; the standing problems remain.
    out=$(KLI_NOW=$((NOW + 86400)) health)
    [ -z "$(awk -F'\t' '$1 == "RESTARTS" || $1 == "EVENTS"' <<< "$out")" ]
    [ -n "$(row PODS crashloop . <<< "$out")" ]
    [ -n "$(row JOBS failed-job . <<< "$out")" ]
}

@test "F07 health: empty input gives no rows and no error" {
    e="$BATS_TEST_TMPDIR/empty.json"
    printf '{"items":[]}' > "$e"
    run health_rows_from_files "$e" "$e" "$e" "$e" "$e"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "F07 health (no jq): table parser finds broken pods and recent restarts" {
    out=$(health_pods_awk < "$DATA/pods.txt")
    [[ "$(row PODS crashloop '^pod/crasher-' <<< "$out")" == CrashLoopBackOff$'\t'"ready=0/1 restarts=10" ]] || false
    [[ "$(row PODS configerror '^pod/bad-probe$' <<< "$out")" == NotReady$'\t'* ]] || false
    [[ "$(row PODS multi-container '^pod/init-fails$' <<< "$out")" == Init:CrashLoopBackOff$'\t'* ]] || false
    [[ "$(row PODS pending '^pod/toobig$' <<< "$out")" == Pending$'\t'* ]] || false
    [ -z "$(row PODS shells . <<< "$out")" ]
    [ -z "$(row PODS failed-job '^pod/done-no-ttl' <<< "$out")" ]
    [[ "$(row RESTARTS oom '^pod/hog-' <<< "$out")" == Restarted$'\t'"10 restarts, last 4m30s ago" ]] || false
}

@test "F07 health (no jq): event parser applies the 15 minute window" {
    out=$(health_events_awk < "$DATA/events.txt")
    [[ "$(row EVENTS crashloop '^pod/crasher-' <<< "$out")" == BackOff$'\t'*"(10s ago)" ]] || false
    [ -z "$(row EVENTS failed-job . <<< "$out")" ]
    [ "$(row EVENTS imagepull '^pod/badimage$' <<< "$out" | wc -l | tr -d ' ')" = "1" ]
}

@test "F07 health: interactive rows keep group, namespace and object as hidden fields" {
    out=$(health | health_render | strip_ansi)
    line=$(grep 'pod/crasher-' <<< "$out" | head -n 1)
    [ "$(cut -f2 <<< "$line")" = "PODS" ]
    [ "$(cut -f3 <<< "$line")" = "crashloop" ]
    [[ "$(cut -f4 <<< "$line")" == pod/crasher-* ]] || false
    [ "$(cut -f5 <<< "$line")" = "CrashLoopBackOff" ]
    # Group title rows carry no object: enter must not jump from them.
    title=$(grep '▌ PODS' <<< "$out")
    [ -z "$(cut -f4 <<< "$title")" ]
    [[ "$(printf '' | health_render | strip_ansi)" == *"No problems found"* ]] || false
}

# --- F08 restarts ---
@test "F08 restarts: sorted by count, with last restart time and reason" {
    out=$(jq -r "$RESTARTS_JQ" "$DATA/pods.json")
    [ "$(wc -l <<< "$out" | tr -d ' ')" = "3" ]
    [ -z "$(awk -F'\t' 'NF != 7' <<< "$out")" ]
    [ "$(grep $'^crashloop\t' <<< "$out" | cut -f3-7)" = $'app\t10\t2026-12-16T16:32:36Z\tError\t1' ]
    [ "$(grep $'^oom\t' <<< "$out" | cut -f3-7)" = $'app\t10\t2026-12-16T16:32:01Z\tOOMKilled\t137' ]
    [ "$(grep $'^multi-container\t' <<< "$out" | cut -f2-4)" = $'init-fails\tinit:migrate\t10' ]
}

@test "F08 restarts: higher counts come first" {
    out=$(jq '.items |= map(if .metadata.namespace == "oom" then .status.containerStatuses[0].restartCount = 42 else . end)' \
        "$DATA/pods.json" | jq -r "$RESTARTS_JQ")
    [ "$(head -n 1 <<< "$out" | cut -f1,4)" = $'oom\t42' ]
}

# --- F09 events ---
@test "F09 events: newest first, 7 columns, lowercase kind/name" {
    out=$(jq -r "$EVENTS_JQ" "$DATA/events.json")
    [ -z "$(awk -F'\t' 'NF != 7' <<< "$out")" ]
    [ "$(head -n 1 <<< "$out" | cut -f1-6)" = $'2026-12-16T16:36:21Z\tcrashloop\tWarning\tBackOff\tpod/crasher-77989d98f6-fdjdw\t29' ]
    [ "$(cut -f1 <<< "$out")" = "$(cut -f1 <<< "$out" | sort -r)" ]
    grep -q $'\tpersistentvolumeclaim/orphan\t' <<< "$out"
}

@test "F09 events: events.k8s.io shaped objects (eventTime, series) are handled" {
    out=$(printf '%s' '{"items":[{"type":"Warning","reason":"R","message":"m","eventTime":"2026-12-16T16:00:00.123456Z","series":{"count":4,"lastObservedTime":"2026-12-16T16:30:00.654321Z"},"involvedObject":{"kind":"Pod","name":"p","namespace":"n"}}]}' | jq -r "$EVENTS_JQ")
    [ "$out" = $'2026-12-16T16:30:00.654321Z\tn\tWarning\tR\tpod/p\t4\tm' ]
}

@test "F09 events: rendered age comes from the timestamp, hidden fields survive" {
    line=$(printf '2026-12-16T16:36:21Z\tcrashloop\tWarning\tBackOff\tpod/crasher-x\t29\tBack-off restarting\n' | events_render | strip_ansi)
    [[ "$(cut -f1 <<< "$line")" =~ ^[[:space:]]+39s[[:space:]]+crashloop ]] || false
    [ "$(cut -f2 <<< "$line")" = "crashloop" ]
    [ "$(cut -f3 <<< "$line")" = "pod/crasher-x" ]
    [ "$(cut -f4 <<< "$line")" = "Back-off restarting" ]
    # jq-less rows carry kubectl's relative age: shown as is.
    line=$(printf '3m41s\tns\tWarning\tR\tpod/p\t-\tmsg\n' | events_render | strip_ansi)
    [[ "$(cut -f1 <<< "$line")" =~ ^[[:space:]]+3m41s[[:space:]] ]] || false
    [[ "$(printf '' | events_render | strip_ansi)" == *"No events"* ]] || false
}

@test "F09 events: state file and title" {
    f="$BATS_TEST_TMPDIR/events-state"
    printf 'ALL\nwarning\nshop\n' > "$f"
    events_state_read "$f"
    [ "$ST_SCOPE" = "ALL" ] && [ "$ST_TYPES" = "warning" ] && [ "$ST_HOME" = "shop" ]
    [ "$(events_title ALL warning)" = " WARNING EVENTS — ALL NAMESPACES " ]
    [ "$(events_title shop all)" = " ALL EVENTS — shop " ]
}

# --- F14 / F17 containers ---
@test "F17 containers: regular, init and ephemeral containers with state" {
    out=$(logs_containers_from_json < "$DATA/pod-duo.json")
    [ "$out" = $'app\trunning\t0\ttrue\nsidecar\trunning\t0\ttrue\ninit:setup\tterminated:Completed\t0\ttrue' ]
    out=$(logs_containers_from_json < "$DATA/pod-init-fails.json")
    [ "$out" = $'app\twaiting:PodInitializing\t0\tfalse\ninit:migrate\twaiting:CrashLoopBackOff\t10\tfalse' ]
    out=$(logs_containers_from_json < "$DATA/pod-ephemeral.json")
    [ "$(head -n 1 <<< "$out")" = $'p1\trunning\t0\ttrue' ]
    grep -q $'^ephemeral:kli-debug-1\tterminated:Completed\t0\tfalse$' <<< "$out"
}

@test "F17 containers: a pod without any status still lists its containers" {
    [ "$(logs_containers_from_json < "$DATA/pod-pending.json")" = $'app\tpending\t0\tfalse' ]
}

@test "F17 containers (no jq): jsonpath rows give the same shape" {
    out=$(logs_containers_from_jsonpath < "$DATA/pod-init-fails.jsonpath.txt")
    [ "$out" = $'app\twaiting:PodInitializing\t0\tfalse\ninit:migrate\twaiting:CrashLoopBackOff\t10\tfalse' ]
    [ "$(printf 'web\t2026-01-01T00:00:00Z||\t3\ttrue\n' | logs_containers_from_jsonpath)" = $'web\trunning\t3\ttrue' ]
    [ "$(printf 'job\t||Error\t0\tfalse\n' | logs_containers_from_jsonpath)" = $'job\tterminated:Error\t0\tfalse' ]
}

@test "F17 containers: picker labels map back to kubectl -c names" {
    [ "$(logs_container_name init:setup)" = "setup" ]
    [ "$(logs_container_name ephemeral:kli-debug-1)" = "kli-debug-1" ]
    [ "$(logs_container_name app)" = "app" ]
    [ -z "$(logs_container_name '')" ]
}

@test "F14 default mode: previous only for a restarted container that is not ready" {
    [ "$(printf 'app\twaiting:CrashLoopBackOff\t6\tfalse\n' | logs_default_mode)" = "previous" ]
    [ "$(printf 'app\trunning\t6\ttrue\n' | logs_default_mode)" = "current" ]
    [ "$(printf 'app\twaiting:ImagePullBackOff\t0\tfalse\n' | logs_default_mode)" = "current" ]
    rows=$'app\trunning\t0\ttrue\nsidecar\twaiting:CrashLoopBackOff\t3\tfalse'
    [ "$(logs_default_mode <<< "$rows")" = "current" ]
    [ "$(logs_default_mode sidecar <<< "$rows")" = "previous" ]
    [ "$(logs_default_mode missing <<< "$rows")" = "current" ]
    [ "$(printf '' | logs_default_mode)" = "current" ]
    [ "$(logs_containers_from_json < "$DATA/pod-init-fails.json" | logs_default_mode init:migrate)" = "previous" ]
}

# --- F15 / F16 logs ---
@test "F16 since: valid durations are normalized" {
    [ "$(logs_normalize_since 5m)" = "5m" ]
    [ "$(logs_normalize_since 1h)" = "1h" ]
    [ "$(logs_normalize_since 90s)" = "90s" ]
    [ "$(logs_normalize_since 1h30m)" = "1h30m" ]
    [ "$(logs_normalize_since ' 6H ')" = "6h" ]
    [ "$(logs_normalize_since 2d)" = "48h" ]
    [ "$(logs_normalize_since 08d)" = "192h" ]
}

@test "F16 since: invalid durations are rejected" {
    for bad in "" 5 m 5x 1w "5 minutes" -5m 5m- 0m 0s 1.5h "1h;id" '$(id)' 1d12h; do
        run logs_normalize_since "$bad"
        [ "$status" -eq 1 ] || { echo "accepted: '$bad'"; false; }
        [ -z "$output" ]
    done
}

@test "F15 workload: kind aliases resolve, unknown kinds are refused" {
    [ "$(logs_workload_parse deployments/chatty)" = "deployments chatty" ]
    [ "$(logs_workload_parse deploy/chatty)" = "deployments chatty" ]
    [ "$(logs_workload_parse deployment.apps/chatty)" = "deployments chatty" ]
    [ "$(logs_workload_parse StatefulSet/db)" = "statefulsets db" ]
    [ "$(logs_workload_parse ds/agent)" = "daemonsets agent" ]
    [ "$(logs_workload_parse rollouts/api)" = "rollouts api" ]
    [ "$(logs_workload_parse rollout.argoproj.io/api)" = "rollouts api" ]
    [ "$(logs_workload_parse pods/x)" = "pods x" ]
    run logs_workload_parse services/x;  [ "$status" -eq 1 ]
    run logs_workload_parse chatty;      [ "$status" -eq 1 ]
    run logs_workload_parse deployments/; [ "$status" -eq 1 ]
}

@test "F15 workload: matchLabels become a label selector" {
    [ "$(printf '%s' '{"app":"chatty"}' | logs_labels_to_selector)" = "app=chatty" ]
    [ "$(printf '%s' '{"app.kubernetes.io/name":"web","tier":"front-end"}' | logs_labels_to_selector)" = "app.kubernetes.io/name=web,tier=front-end" ]
    [ -z "$(printf '' | logs_labels_to_selector)" ]
}

@test "F15 format: pod prefix, optional time, tabs in the line preserved" {
    rows=$'2026-12-16T16:25:30.123456789Z\tpod-a\tERROR upstream timeout\n2026-12-16T16:25:31.000000000Z\tpod-b\tcol1\tcol2'
    [ "$(logs_format 1 0 0 <<< "$rows")" = $'[pod-a] ERROR upstream timeout\n[pod-b] col1\tcol2' ]
    [ "$(logs_format 1 0 1 <<< "$rows" | head -n 1)" = "16:25:30 [pod-a] ERROR upstream timeout" ]
    [ "$(logs_format 0 0 0 <<< "$rows" | head -n 1)" = "ERROR upstream timeout" ]
    colored=$(logs_format 1 1 0 <<< "$rows")
    [ "$(strip_ansi <<< "$colored")" = "$(logs_format 1 0 0 <<< "$rows")" ]
    # Two pods, two different colors.
    [ "$(grep -o $'\x1b\\[[0-9;]*m\\[pod-' <<< "$colored" | sort -u | wc -l | tr -d ' ')" = "2" ]
}

@test "F14 previous: the kubelet's restart-window answer is recognized" {
    f="$BATS_TEST_TMPDIR/out"
    echo "unable to retrieve container logs for containerd://33999beed2c8" > "$f"
    logs_is_transient "$f"
    echo "FATAL: DATABASE_URL is not set" > "$f"
    refute logs_is_transient "$f"
    refute logs_is_transient "$BATS_TEST_TMPDIR/missing"
}

# --- F18 exec ---
@test "F18 shell candidates: configured shell first, then bash, then sh" {
    [ "$(exec_shell_candidates '')" = "bash sh" ]
    [ "$(exec_shell_candidates zsh)" = "zsh bash sh" ]
    [ "$(exec_shell_candidates /bin/ash)" = "/bin/ash bash sh" ]
    [ "$(exec_shell_candidates sh)" = "sh bash" ]
    [ "$(exec_shell_candidates bash)" = "bash sh" ]
}

@test "F18 shell candidates: an unsafe config value is ignored" {
    [ "$(exec_shell_candidates 'sh -c reboot')" = "bash sh" ]
    [ "$(exec_shell_candidates 'bash;id')" = "bash sh" ]
    [ "$(exec_shell_candidates '$(id)')" = "bash sh" ]
}

@test "F18 missing shell is told apart from an exec that cannot happen" {
    exec_is_missing_binary 'error: Internal error occurred: error executing command in container: failed to exec in container: failed to start exec "99": OCI runtime exec failed: exec failed: unable to start container process: exec: "bash": executable file not found in $PATH'
    exec_is_missing_binary 'OCI runtime exec failed: exec failed: unable to start container process: exec: "/bin/zsh": stat /bin/zsh: no such file or directory'
    refute exec_is_missing_binary 'error: unable to upgrade connection: container not found ("app")'
    refute exec_is_missing_binary 'Error from server (BadRequest): pod toobig does not have a host assigned'
    refute exec_is_missing_binary 'Error from server (Forbidden): pods "x" is forbidden: User cannot create resource "pods/exec"'
}

# --- F19 debug ---
@test "F19 image reference validation" {
    debug_valid_image busybox
    debug_valid_image busybox:1.36
    debug_valid_image registry.k8s.io/e2e-test-images/agnhost:2.47
    debug_valid_image ghcr.io/org/tool@sha256:abcdef0123
    refute debug_valid_image ''
    refute debug_valid_image 'busybox; rm -rf /'
    refute debug_valid_image '--privileged'
    refute debug_valid_image 'bad image'
}

@test "F19 target: only a running regular container is shared" {
    rows=$'app\trunning\t0\ttrue\ninit:setup\tterminated:Completed\t0\ttrue\nephemeral:kli-debug-1\trunning\t0\tfalse'
    [ "$(debug_pick_target '' <<< "$rows")" = "app" ]
    [ "$(debug_pick_target app <<< "$rows")" = "app" ]
    two=$'app\trunning\t0\ttrue\nsidecar\trunning\t0\ttrue'
    [ -z "$(debug_pick_target '' <<< "$two")" ]
    [ "$(debug_pick_target sidecar <<< "$two")" = "sidecar" ]
    crashed=$'app\twaiting:CrashLoopBackOff\t7\tfalse'
    [ -z "$(debug_pick_target app <<< "$crashed")" ]
    [ -z "$(debug_pick_target '' <<< "$crashed")" ]
}

@test "F19 names: generated container name and node debug pod parsing" {
    [[ "$(debug_container_name)" =~ ^kli-debug-[0-9]{5}$ ]] || false
    out="Creating debugging pod node-debugger-kli-test-worker2-td57w with container debugger on node kli-test-worker2."
    [ "$(debug_node_pod_name <<< "$out")" = "node-debugger-kli-test-worker2-td57w" ]
    [ -z "$(debug_node_pod_name <<< "error: nodes \"x\" not found")" ]
}

# --- read-only: no cluster needed, the guard runs before any kubectl call ---
@test "read-only: kli-exec refuses with exit 3 before touching the cluster" {
    export KUBECONFIG="$BATS_TEST_TMPDIR/none" KLI_TEST_CONTEXT=some-ctx KLI_READONLY=1
    run "$KLI_ROOT/libexec/kli-exec" -n default --pod x --embedded
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused"*"exec"*"read-only"* ]] || false
    run "$KLI_ROOT/libexec/kli-exec" --detect-shell x -n default
    [ "$status" -eq 3 ]
}

@test "read-only: kli-debug refuses with exit 3 for pods and nodes" {
    export KUBECONFIG="$BATS_TEST_TMPDIR/none" KLI_TEST_CONTEXT=some-ctx KLI_READONLY=1
    run "$KLI_ROOT/libexec/kli-debug" -n default --pod x --command 'echo hi'
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused"*"debug"*"read-only"* ]] || false
    run "$KLI_ROOT/libexec/kli-debug" --node n1 --embedded
    [ "$status" -eq 3 ]
}

@test "read-only: a context listed in readonly_contexts is enough" {
    export KUBECONFIG="$BATS_TEST_TMPDIR/none" KLI_TEST_CONTEXT=audit-cluster
    write_config "readonly_contexts=audit-*"
    run "$KLI_ROOT/libexec/kli-exec" -n default --pod x
    [ "$status" -eq 3 ]
    run "$KLI_ROOT/libexec/kli-debug" -n default --pod x
    [ "$status" -eq 3 ]
}

@test "argument validation happens before any cluster access" {
    export KUBECONFIG="$BATS_TEST_TMPDIR/none" KLI_TEST_CONTEXT=some-ctx
    run "$KLI_ROOT/libexec/kli-logs" -n default --pod x --since 5x --no-follow
    [ "$status" -eq 2 ]
    [[ "$output" == *"Invalid --since"* ]] || false
    run "$KLI_ROOT/libexec/kli-logs" -n default --pod x --tail abc --no-follow
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-logs" -n default --workload services/x --no-follow
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-logs" -n default --no-follow
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-debug" -n default --pod x --image 'bad image' --command true
    [ "$status" -eq 2 ]
    run "$KLI_ROOT/libexec/kli-exec" -n default
    [ "$status" -eq 2 ]
}
