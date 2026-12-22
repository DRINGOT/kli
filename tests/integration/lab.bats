#!/usr/bin/env bats
# kli lab against the dedicated kind cluster "kli-lab": every scenario is
# started, fails its check, is fixed with its own solution.md, then passes.
# The cluster is created once and left running for the next run.

load ../lib/helpers

LAB_KC="$KLI_ROOT/tests/.kubeconfig-lab"

lab_available() {
    command -v docker >/dev/null 2>&1 && command -v kind >/dev/null 2>&1 \
        && command -v kubectl >/dev/null 2>&1 && docker info >/dev/null 2>&1
}

setup_file() {
    lab_available || return 0
    if ! kind get clusters 2>/dev/null | grep -qx kli-lab; then
        kind create cluster --name kli-lab --kubeconfig "$LAB_KC" --wait 120s >/dev/null 2>&1 || return 0
    else
        kind export kubeconfig --name kli-lab --kubeconfig "$LAB_KC" >/dev/null 2>&1 || return 0
    fi
}

teardown_file() {
    lab_available || return 0
    [[ "$(KUBECONFIG="$LAB_KC" kubectl config current-context 2>/dev/null)" == "kind-kli-lab" ]] || return 0
    # Leave the shared lab cluster clean: no scenario namespace, taint or label.
    KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab taint nodes --all kli-lab/maintenance- >/dev/null 2>&1 || true
    KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab label nodes --all disktype- >/dev/null 2>&1 || true
    KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab get ns -o name 2>/dev/null | grep '^namespace/lab-' \
        | xargs -n 20 env KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab delete --wait=false >/dev/null 2>&1 || true
}

setup() {
    setup_kli_env
    export KLI_LAB_KUBECONFIG="$LAB_KC"
    LAB="$KLI_ROOT/libexec/kli-lab"
}

require_lab() {
    lab_available || skip "docker/kind not available"
    [[ "$(KUBECONFIG="$LAB_KC" kubectl config current-context 2>/dev/null)" == "kind-kli-lab" ]] \
        || skip "kind-kli-lab cluster not available"
    KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab get ns default --request-timeout=10s >/dev/null 2>&1 \
        || skip "kind-kli-lab cluster unreachable"
}

lab_k() { KUBECONFIG="$LAB_KC" kubectl --context kind-kli-lab "$@"; }

# CI spreads the scenarios over runners: LAB_SHARD=i/n keeps every n-th one,
# in the order of share/labs, starting at the i-th. Unset: all of them.
lab_in_shard() {
    [[ -n "${LAB_SHARD:-}" ]] || return 0
    local i="${LAB_SHARD%/*}" n="${LAB_SHARD#*/}" pos
    pos=$(cd "$KLI_ROOT/share/labs" && ls -d -- */ | sed 's|/$||' | grep -nxF -- "$1" | cut -d: -f1)
    [[ -n "$pos" ]] || pos=$(printf '%s' "$1" | cksum | cut -d' ' -f1)
    (( (pos - 1) % n == i - 1 ))
}

# start -> check fails -> apply solution.md -> check passes -> reset
lab_roundtrip() {
    local id="$1" ns="lab-${1//\//-}"
    lab_in_shard "$id" || skip "lab shard ${LAB_SHARD}"

    run "$LAB" start "$id"
    [ "$status" -eq 0 ] || { echo "$output"; cat "$KLI_STATE_DIR/lab/setup.log" 2>/dev/null; return 1; }
    [[ "$output" == *"export KUBECONFIG=$LAB_KC"* ]] || false
    [[ "$output" == *"namespace"*"$ns"* ]] || false
    lab_k get namespace "$ns" >/dev/null

    run "$LAB" status --plain
    [[ "$output" == *"scenario=$id"* ]] || false
    [[ "$output" == *"namespace=$ns"* ]] || false

    export LAB_CHECK_TIMEOUT=3
    run "$LAB" check
    [ "$status" -eq 1 ] || { echo "check passed on the broken scenario: $output"; return 1; }
    [[ "$output" == *"Not solved yet"* ]] || false

    run "$LAB" hint
    [[ "$output" == *"Hint 1/"* ]] || false

    "$LAB" solution --script > "$BATS_TEST_TMPDIR/fix.sh"
    [ -s "$BATS_TEST_TMPDIR/fix.sh" ]
    # The fix is what a user would paste after `export KUBECONFIG=<lab>`.
    run env KUBECONFIG="$LAB_KC" bash -e "$BATS_TEST_TMPDIR/fix.sh"
    [ "$status" -eq 0 ] || { echo "solution failed: $output"; return 1; }

    export LAB_CHECK_TIMEOUT=10
    wait_for 18 "$LAB" check || { "$LAB" check; lab_k get all -n "$ns"; return 1; }
    run "$LAB" check
    [ "$status" -eq 0 ]
    [[ "$output" == *"Solved!"* ]] || false

    run "$LAB" reset
    [ "$status" -eq 0 ]
    run lab_k get namespace "$ns"
    [ "$status" -ne 0 ]
    run "$LAB" status --plain
    [[ "$output" == *"scenario=-"* ]] || false
}

@test "lab: status reports the dedicated cluster and kubeconfig" {
    require_lab
    run "$LAB" status --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"cluster=running"* ]] || false
    [[ "$output" == *"kubeconfig=$LAB_KC"* ]] || false
    [[ "$output" == *"scenario=-"* ]] || false
}

@test "lab: unknown scenario id" {
    require_lab
    run "$LAB" start no-such-scenario
    [ "$status" -eq 2 ]
    [[ "$output" == *"Unknown scenario"* ]] || false
    run "$LAB" start ../../etc
    [ "$status" -eq 2 ]
}

@test "lab scenario: crashloop-env" {
    require_lab
    lab_roundtrip crashloop-env
}

@test "lab scenario: image-typo" {
    require_lab
    lab_roundtrip image-typo
}

@test "lab scenario: missing-cm-key" {
    require_lab
    lab_roundtrip missing-cm-key
}

@test "lab scenario: taint-unschedulable (reset removes the taint)" {
    require_lab
    lab_roundtrip taint-unschedulable
    [ -z "$(lab_k get nodes -o jsonpath='{.items[*].spec.taints[?(@.key=="kli-lab/maintenance")].key}')" ]
}

@test "lab scenario: svc-selector" {
    require_lab
    lab_roundtrip svc-selector
}

@test "lab scenario: oom-killed" {
    require_lab
    lab_roundtrip oom-killed
}

@test "lab scenario: liveness-port" {
    require_lab
    lab_roundtrip liveness-port
}

@test "lab scenario: init-wait-svc" {
    require_lab
    lab_roundtrip init-wait-svc
}

@test "lab scenario: quota-limits" {
    require_lab
    lab_roundtrip quota-limits
}

@test "lab scenario: limitrange-max" {
    require_lab
    lab_roundtrip limitrange-max
}

@test "lab scenario: pvc-bad-storageclass" {
    require_lab
    lab_roundtrip pvc-bad-storageclass
}

@test "lab scenario: svc-port-name" {
    require_lab
    lab_roundtrip svc-port-name
}

@test "lab scenario: secret-volume-missing" {
    require_lab
    lab_roundtrip secret-volume-missing
}

@test "lab scenario: bad-command" {
    require_lab
    lab_roundtrip bad-command
}

@test "lab scenario: job-backoff" {
    require_lab
    lab_roundtrip job-backoff
}

@test "lab scenario: cronjob-suspended" {
    require_lab
    lab_roundtrip cronjob-suspended
}

@test "lab scenario: scaled-to-zero" {
    require_lab
    lab_roundtrip scaled-to-zero
}

@test "lab scenario: anti-affinity" {
    require_lab
    lab_roundtrip anti-affinity
}

@test "lab scenario: run-as-nonroot" {
    require_lab
    lab_roundtrip run-as-nonroot
}

@test "lab scenario: rollout-undo" {
    require_lab
    lab_roundtrip rollout-undo
}

@test "lab scenario: rbac-rolebinding" {
    require_lab
    lab_roundtrip rbac-rolebinding
}

@test "lab scenario: wrong-svc-dns" {
    require_lab
    lab_roundtrip wrong-svc-dns
}

@test "lab scenario: cm-mount-path" {
    require_lab
    lab_roundtrip cm-mount-path
}

@test "lab scenario: pdb-blocks-drain" {
    require_lab
    lab_roundtrip pdb-blocks-drain
}

@test "lab scenario: missing-sa" {
    require_lab
    lab_roundtrip missing-sa
}

@test "lab scenario: readonly-rootfs" {
    require_lab
    lab_roundtrip readonly-rootfs
}

@test "lab scenario: stale-config-env" {
    require_lab
    lab_roundtrip stale-config-env
}

@test "lab scenario: rollout-paused" {
    require_lab
    lab_roundtrip rollout-paused
}

@test "lab scenario: cpu-request-too-high" {
    require_lab
    lab_roundtrip cpu-request-too-high
}

@test "lab scenario: pvc-claim-name" {
    require_lab
    lab_roundtrip pvc-claim-name
}

@test "lab scenario: image-pull-never" {
    require_lab
    lab_roundtrip image-pull-never
}

@test "lab scenario: env-missing" {
    require_lab
    lab_roundtrip env-missing
}

@test "lab scenario: command-typo" {
    require_lab
    lab_roundtrip command-typo
}

@test "lab scenario: svc-extra-selector" {
    require_lab
    lab_roundtrip svc-extra-selector
}

@test "lab scenario: configmap-missing" {
    require_lab
    lab_roundtrip configmap-missing
}

@test "lab scenario: secret-env-key" {
    require_lab
    lab_roundtrip secret-env-key
}

@test "lab scenario: job-suspended" {
    require_lab
    lab_roundtrip job-suspended
}

@test "lab scenario: service-no-selector" {
    require_lab
    lab_roundtrip service-no-selector
}

@test "lab scenario: volume-readonly" {
    require_lab
    lab_roundtrip volume-readonly
}

@test "lab scenario: readiness-port" {
    require_lab
    lab_roundtrip readiness-port
}

@test "lab scenario: quota-pod-count" {
    require_lab
    lab_roundtrip quota-pod-count
}

@test "lab scenario: daemonset-nodeselector" {
    require_lab
    lab_roundtrip daemonset-nodeselector
}

@test "lab scenario: memory-request-too-high" {
    require_lab
    lab_roundtrip memory-request-too-high
}

@test "lab scenario: cm-volume-name" {
    require_lab
    lab_roundtrip cm-volume-name
}

@test "lab scenario: job-parallelism-zero" {
    require_lab
    lab_roundtrip job-parallelism-zero
}

@test "lab scenario: configmap-bad-value" {
    require_lab
    lab_roundtrip configmap-bad-value
}

@test "lab scenario: node-cordoned" {
    require_lab
    lab_roundtrip node-cordoned
}

@test "lab scenario: probe-missing-binary" {
    require_lab
    lab_roundtrip probe-missing-binary
}

@test "lab scenario: cm-volume-key" {
    require_lab
    lab_roundtrip cm-volume-key
}

@test "lab scenario: hostpath-type" {
    require_lab
    lab_roundtrip hostpath-type
}

@test "lab scenario: cronjob-schedule-never" {
    require_lab
    lab_roundtrip cronjob-schedule-never
}

@test "lab scenario: downward-api-label" {
    require_lab
    lab_roundtrip downward-api-label
}

@test "lab scenario: automount-token" {
    require_lab
    lab_roundtrip automount-token
}

@test "lab scenario: svc-externalname" {
    require_lab
    lab_roundtrip svc-externalname
}

@test "lab scenario: priorityclass-missing" {
    require_lab
    lab_roundtrip priorityclass-missing
}

@test "lab scenario: pod-affinity-unmatched" {
    require_lab
    lab_roundtrip pod-affinity-unmatched
}

@test "lab scenario: sidecar-crash" {
    require_lab
    lab_roundtrip sidecar-crash
}

@test "lab scenario: poststart-hook" {
    require_lab
    lab_roundtrip poststart-hook
}

@test "lab scenario: job-active-deadline" {
    require_lab
    lab_roundtrip job-active-deadline
}

@test "lab scenario: nodeport-mismatch" {
    require_lab
    lab_roundtrip nodeport-mismatch
}

@test "lab scenario: svc-protocol-udp" {
    require_lab
    lab_roundtrip svc-protocol-udp
}

@test "lab scenario: cm-immutable" {
    require_lab
    lab_roundtrip cm-immutable
}

@test "lab scenario: secret-base64" {
    require_lab
    lab_roundtrip secret-base64
}

@test "lab scenario: env-from-prefix" {
    require_lab
    lab_roundtrip env-from-prefix
}

@test "lab scenario: hostport-conflict" {
    require_lab
    lab_roundtrip hostport-conflict
}

@test "lab scenario: secret-other-ns" {
    require_lab
    lab_roundtrip secret-other-ns
}

@test "lab scenario: svc-two-faults" {
    require_lab
    lab_roundtrip svc-two-faults
}

@test "lab scenario: image-then-probe" {
    require_lab
    lab_roundtrip image-then-probe
}

@test "lab scenario: pdb-unhealthy-pods" {
    require_lab
    lab_roundtrip pdb-unhealthy-pods
}

@test "lab scenario: rbac-apigroup" {
    require_lab
    lab_roundtrip rbac-apigroup
}

@test "lab scenario: subpath-missing-key" {
    require_lab
    lab_roundtrip subpath-missing-key
}

@test "lab scenario: init-order" {
    require_lab
    lab_roundtrip init-order
}

@test "lab scenario: cross-ns-dns" {
    require_lab
    lab_roundtrip cross-ns-dns
}

@test "lab scenario: quota-needs-limitrange" {
    require_lab
    lab_roundtrip quota-needs-limitrange
}

@test "lab scenario: pod-restart-always" {
    require_lab
    lab_roundtrip pod-restart-always
}

@test "lab scenario: selector-immutable" {
    require_lab
    lab_roundtrip selector-immutable
}

@test "lab scenario: pvc-accessmode" {
    require_lab
    lab_roundtrip pvc-accessmode
}

@test "lab scenario: probe-named-port" {
    require_lab
    lab_roundtrip probe-named-port
}

@test "lab scenario: pv-static-mismatch" {
    require_lab
    lab_roundtrip pv-static-mismatch
}

@test "lab scenario: rbac-clusterrole-nodes" {
    require_lab
    lab_roundtrip rbac-clusterrole-nodes
}

@test "lab scenario: svc-endpoints-manual" {
    require_lab
    lab_roundtrip svc-endpoints-manual
}

@test "lab scenario: headless-sts-dns" {
    require_lab
    lab_roundtrip headless-sts-dns
}

@test "lab scenario: sts-storageclass" {
    require_lab
    lab_roundtrip sts-storageclass
}

@test "lab scenario: readiness-gate" {
    require_lab
    lab_roundtrip readiness-gate
}

@test "lab scenario: toleration-value" {
    require_lab
    lab_roundtrip toleration-value
}

@test "lab scenario: topology-spread-zone" {
    require_lab
    lab_roundtrip topology-spread-zone
}

@test "lab scenario: pod-finalizer" {
    require_lab
    lab_roundtrip pod-finalizer
}

@test "lab scenario: rollout-undo-two-back" {
    require_lab
    lab_roundtrip rollout-undo-two-back
}

@test "lab scenario: pod-security-restricted" {
    require_lab
    lab_roundtrip pod-security-restricted
}

@test "lab scenario: sts-broken-rollout" {
    require_lab
    lab_roundtrip sts-broken-rollout
}

@test "lab scenario: localhost-bind" {
    require_lab
    lab_roundtrip localhost-bind
}

@test "lab scenario: memory-unit-typo" {
    require_lab
    lab_roundtrip memory-unit-typo
}

@test "lab scenario: slow-start-liveness" {
    require_lab
    lab_roundtrip slow-start-liveness
}

@test "lab scenario: dns-policy-none" {
    require_lab
    lab_roundtrip dns-policy-none
}

@test "lab scenario: hostnetwork-dns" {
    require_lab
    lab_roundtrip hostnetwork-dns
}

@test "lab scenario: cm-subpath-no-update" {
    require_lab
    lab_roundtrip cm-subpath-no-update
}

@test "lab scenario: init-crash" {
    require_lab
    lab_roundtrip init-crash
}

@test "lab scenario: probe-path-404" {
    require_lab
    lab_roundtrip probe-path-404
}

@test "lab scenario: client-wrong-port" {
    require_lab
    lab_roundtrip client-wrong-port
}

@test "lab scenario: rollout-quota-surge" {
    require_lab
    lab_roundtrip rollout-quota-surge
}

@test "lab scenario: emptydir-not-shared" {
    require_lab
    lab_roundtrip emptydir-not-shared
}

@test "lab scenario: min-ready-seconds" {
    require_lab
    lab_roundtrip min-ready-seconds
}

@test "lab: reset undoes cluster-level changes of an unsolved scenario" {
    require_lab
    run "$LAB" start taint-unschedulable
    [ "$status" -eq 0 ]
    [ -n "$(lab_k get nodes -o jsonpath='{.items[*].spec.taints[?(@.key=="kli-lab/maintenance")].key}')" ]
    # Starting another scenario resets the previous one first.
    run "$LAB" start svc-selector
    [ "$status" -eq 0 ]
    [[ "$output" == *"Resetting the previous scenario"* ]] || false
    [ -z "$(lab_k get nodes -o jsonpath='{.items[*].spec.taints[?(@.key=="kli-lab/maintenance")].key}')" ]
    run lab_k get namespace lab-taint-unschedulable
    [ "$status" -ne 0 ]
    run "$LAB" reset
    [ "$status" -eq 0 ]
}

@test "lab: scenarios never touch the kind test cluster kubeconfig" {
    require_lab
    # tests/lib/env.sh exports KUBECONFIG=tests/.kubeconfig: kli-lab must ignore it.
    [ "$KUBECONFIG" != "$LAB_KC" ]
    before=""
    [ -f "$KUBECONFIG" ] && before=$(cksum < "$KUBECONFIG")
    run "$LAB" start crashloop-env
    [ "$status" -eq 0 ]
    run "$LAB" reset
    [ "$status" -eq 0 ]
    after=""
    [ -f "$KUBECONFIG" ] && after=$(cksum < "$KUBECONFIG")
    [ "$before" = "$after" ]
    if [ -f "$KUBECONFIG" ] && kubectl config current-context 2>/dev/null | grep -q '^kind-kli-test$'; then
        run kubectl get namespace lab-crashloop-env
        [ "$status" -ne 0 ]
    fi
}

install_sample_pack() {
    run bash -c "echo y | '$LAB' install '$KLI_ROOT/share/packs/cka-sample'"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    run "$LAB" list --plain
    [[ "$output" == *"cka-sample/probe-failing"* ]] || false
}

@test "pack scenario: cka-sample/probe-failing (install, list, start, check)" {
    require_lab
    install_sample_pack
    lab_roundtrip cka-sample/probe-failing
}

@test "pack scenario: cka-sample/node-selector" {
    require_lab
    install_sample_pack
    lab_roundtrip cka-sample/node-selector
}

@test "pack scenario: cka-sample/service-port" {
    require_lab
    install_sample_pack
    lab_roundtrip cka-sample/service-port
}
