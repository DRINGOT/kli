#!/usr/bin/env bats
# kli-compare against the two kind clusters (kind-kli-test = left, kind-kli-lab
# = right). Everything lives in the t-compare namespace, created here on both.

load ../lib/helpers

LAB_KUBECONFIG="$KLI_ROOT/tests/.kubeconfig-lab"
NS=t-compare

# Merged view of both kind kubeconfigs; no real kubeconfig is read or written.
merged_kubeconfig() {
    local merged="$KLI_TEST_KUBECONFIG:$LAB_KUBECONFIG"
    if [[ "$(KUBECONFIG="$merged" kubectl config current-context 2>/dev/null)" != "kind-kli-test" ]]; then
        printf 'apiVersion: v1\nkind: Config\ncurrent-context: kind-kli-test\n' > "$BATS_FILE_TMPDIR/overlay.yaml"
        merged="$BATS_FILE_TMPDIR/overlay.yaml:$merged"
    fi
    printf '%s' "$merged"
}

both_ready() {
    command -v kubectl >/dev/null || return 1
    [[ -f "$LAB_KUBECONFIG" ]] || return 1
    local kc
    kc=$(merged_kubeconfig)
    [[ "$(KUBECONFIG="$kc" kubectl config current-context 2>/dev/null)" == "kind-kli-test" ]] || return 1
    KUBECONFIG="$kc" kubectl --context kind-kli-test get ns default --request-timeout=5s >/dev/null 2>&1 || return 1
    KUBECONFIG="$kc" kubectl --context kind-kli-lab get ns default --request-timeout=5s >/dev/null 2>&1
}

# api_manifest IMAGE REPLICAS LOG_LEVEL MEMORY_LIMIT EXTRA_ENV_NAME
api_manifest() {
    cat <<EOF
apiVersion: v1
kind: Namespace
metadata: {name: $NS}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: $NS
  labels: {app.kubernetes.io/version: "$6"}
spec:
  replicas: $2
  selector: {matchLabels: {app: api}}
  template:
    metadata: {labels: {app: api}}
    spec:
      initContainers:
        - name: migrate
          image: busybox:1.36
          command: ["true"]
      containers:
        - name: app
          image: $1
          resources:
            requests: {cpu: 10m, memory: 16Mi}
            limits: {memory: $4}
          envFrom:
            - configMapRef: {name: api-config}
          env:
            - {name: LOG_LEVEL, value: "$3"}
            - {name: REGION, value: "eu"}
            - {name: $5, value: "1"}
            - name: DB_PASSWORD
              valueFrom: {secretKeyRef: {name: api-db, key: password}}
            - name: POD_NAME
              valueFrom: {fieldRef: {fieldPath: metadata.name}}
EOF
}

setup_file() {
    both_ready || return 0
    local kc
    kc=$(merged_kubeconfig)
    api_manifest registry.k8s.io/pause:3.9 2 debug 64Mi ONLY_LEFT 1.4.0 | \
        KUBECONFIG="$kc" kubectl --context kind-kli-test apply -f - >/dev/null
    api_manifest registry.k8s.io/pause:3.10 3 info 128Mi ONLY_RIGHT 1.5.0 | \
        KUBECONFIG="$kc" kubectl --context kind-kli-lab apply -f - >/dev/null
    # Exists on the left only: the right side must report it as not found.
    KUBECONFIG="$kc" kubectl --context kind-kli-test -n "$NS" create deployment solo \
        --image=registry.k8s.io/pause:3.9 >/dev/null
    # A second namespace on the left, for the same-context comparison.
    KUBECONFIG="$kc" kubectl --context kind-kli-test create namespace "$NS-b" >/dev/null
    KUBECONFIG="$kc" kubectl --context kind-kli-test -n "$NS-b" create deployment api \
        --image=registry.k8s.io/pause:3.9 >/dev/null
}

teardown_file() {
    both_ready || return 0
    local kc
    kc=$(merged_kubeconfig)
    KUBECONFIG="$kc" kubectl --context kind-kli-test delete ns "$NS" "$NS-b" --ignore-not-found --wait=false >/dev/null 2>&1
    KUBECONFIG="$kc" kubectl --context kind-kli-lab delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
    return 0
}

setup() {
    setup_kli_env
    TAB=$(printf '\t')
    COMPARE="$KLI_ROOT/libexec/kli-compare"
}

require_both() {
    require_kind
    both_ready || skip "second kind cluster (kind-kli-lab) not available"
    KUBECONFIG=$(merged_kubeconfig)
    export KUBECONFIG
}

# row FIELD: the TSV row of that field in $output.
row() { printf '%s\n' "$output" | awk -F'\t' -v f="$1" '$1 == f'; }

# with_kubectl_log CMD...: run CMD with a kubectl that logs every invocation.
with_kubectl_log() {
    local real shim="$BATS_TEST_TMPDIR/shim"
    real=$(command -v kubectl)
    mkdir -p "$shim"
    KUBECTL_LOG="$BATS_TEST_TMPDIR/kubectl.log"
    : > "$KUBECTL_LOG"
    printf '#!/bin/sh\necho " $* " >> "%s"\nexec "%s" "$@"\n' "$KUBECTL_LOG" "$real" > "$shim/kubectl"
    chmod +x "$shim/kubectl"
    PATH="$shim:$PATH" "$@"
}

# on_tty CMD...: run CMD with a terminal as stdout (interactive mode), fzf
# being the recording fake.
on_tty() {
    command -v script >/dev/null || skip "script(1) not available"
    if [[ "$(uname)" == "Darwin" ]]; then
        script -q /dev/null "$@" </dev/null
    else
        script -qec "$(printf '%q ' "$@")" /dev/null </dev/null
    fi
}

# --- pure functions -----------------------------------------------------------

@test "compare: kind aliases resolve to the canonical resource" {
    KLI_SOURCE_ONLY=1 source "$KLI_ROOT/libexec/kli-compare"
    [ "$(compare_kind deploy)" = "deployments" ]
    [ "$(compare_kind Deployment)" = "deployments" ]
    [ "$(compare_kind sts)" = "statefulsets" ]
    [ "$(compare_kind ds)" = "daemonsets" ]
    [ "$(compare_kind rollout)" = "rollouts.argoproj.io" ]
    [ "$(compare_kind rollouts)" = "rollouts.argoproj.io" ]
    run compare_kind pods
    [ "$status" -ne 0 ]
}

@test "compare: kubectl errors map to one clear reason" {
    KLI_SOURCE_ONLY=1 source "$KLI_ROOT/libexec/kli-compare"
    [ "$(compare_why 'Error from server (NotFound): deployments.apps "x" not found' deployments x ns1)" = "deployments/x not found in namespace ns1" ]
    [ "$(compare_why 'Error from server (Forbidden): deployments.apps is forbidden' deployments x ns1)" = "no permission to get deployments in namespace ns1" ]
    [[ "$(compare_why "error: the server doesn't have a resource type \"rollouts\"" rollouts.argoproj.io x ns1)" == "resource type rollouts.argoproj.io does not exist"* ]] || false
    [[ "$(compare_why 'dial tcp 127.0.0.1:1: connect: connection refused' deployments x ns1)" == "cluster unreachable"* ]]
}

@test "compare: rows cover statefulsets, daemonsets and rollouts without a cluster" {
    command -v jq >/dev/null || skip "jq not installed"
    KLI_SOURCE_ONLY=1 source "$KLI_ROOT/libexec/kli-compare"
    local l="$BATS_TEST_TMPDIR/l.json" r="$BATS_TEST_TMPDIR/r.json"
    # DaemonSet: no replicas row; updateStrategy is read.
    echo '{"spec":{"updateStrategy":{"type":"RollingUpdate","rollingUpdate":{"maxUnavailable":1}},"template":{"spec":{"nodeSelector":{"pool":"a"},"tolerations":[{"operator":"Exists"}],"containers":[{"name":"agent","image":"a:1","envFrom":[{"secretRef":{"name":"creds"},"prefix":"X_"}]}]}}}}' > "$l"
    echo '{"spec":{"updateStrategy":{"type":"OnDelete"},"template":{"spec":{"serviceAccountName":"agent","containers":[{"name":"agent","image":"a:1"},{"name":"sidecar","image":"s:1"}]}}}}' > "$r"
    run compare_rows "$l" "$r"
    [ "$status" -eq 0 ]
    ! row replicas | grep -q . || false
    [ "$(row strategy)" = "strategy${TAB}RollingUpdate (maxUnavailable=1)${TAB}OnDelete${TAB}differs" ]
    [ "$(row serviceAccount)" = "serviceAccount${TAB}default${TAB}agent${TAB}differs" ]
    [ "$(row nodeSelector)" = "nodeSelector${TAB}pool=a${TAB}-${TAB}differs" ]
    [ "$(row tolerations)" = "tolerations${TAB}1${TAB}0${TAB}differs" ]
    [ "$(row 'container[agent].image')" = "container[agent].image${TAB}a:1${TAB}a:1${TAB}same" ]
    [ "$(row 'container[agent].envFrom')" = "container[agent].envFrom${TAB}secret/creds (prefix X_)${TAB}-${TAB}left-only" ]
    [ "$(row 'container[sidecar].image')" = "container[sidecar].image${TAB}-${TAB}s:1${TAB}right-only" ]
    # Rollout: the strategy is a key, not a type.
    echo '{"spec":{"replicas":2,"strategy":{"canary":{"steps":[{"setWeight":20},{"pause":{}}]}},"template":{"spec":{"containers":[]}}}}' > "$l"
    echo '{"spec":{"replicas":2,"strategy":{"blueGreen":{"activeService":"a"}},"workloadRef":{"kind":"Deployment","name":"api"}}}' > "$r"
    run compare_rows "$l" "$r"
    [ "$status" -eq 0 ]
    [ "$(row strategy)" = "strategy${TAB}canary (2 steps)${TAB}blueGreen${TAB}differs" ]
    [ "$(row workloadRef)" = "workloadRef${TAB}-${TAB}Deployment/api${TAB}right-only" ]
}

# --- usage --------------------------------------------------------------------

@test "compare: --help prints usage" {
    run "$COMPARE" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"kli-compare <kind>/<name>"*"--with CONTEXT"* ]]
}

@test "compare: bad target, unsupported kind and unknown option exit 2 in one line" {
    run "$COMPARE" --with kind-kli-lab
    [ "$status" -eq 2 ]
    [ "${#lines[@]}" -eq 1 ]
    run "$COMPARE" pods/x --with kind-kli-lab
    [ "$status" -eq 2 ]
    [[ "$output" == *"unsupported kind 'pods'"* ]] || false
    [ "${#lines[@]}" -eq 1 ]
    run "$COMPARE" deploy/api --frobnicate
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown option '--frobnicate'"* ]] || false
    [ "${#lines[@]}" -eq 1 ]
}

@test "compare: missing --with without a terminal is a one-line error, exit 2" {
    require_both
    run "$COMPARE" deploy/api -n "$NS"
    [ "$status" -eq 2 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"--with CONTEXT is required"* ]]
}

@test "compare: without jq one clear line, exit 1" {
    require_both
    KLI_NO_JQ=1 run "$COMPARE" deploy/api -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"jq is required"* ]]
}

# --- the report ---------------------------------------------------------------

@test "compare: plain report names both sides, lists every field with its status" {
    require_both
    run "$COMPARE" deploy/api -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# left: kind-kli-test $NS/deployments/api" ]
    [ "${lines[1]}" = "# right: kind-kli-lab $NS/deployments/api" ]
    [ "${lines[2]}" = "FIELD${TAB}LEFT${TAB}RIGHT${TAB}STATUS" ]
    [ "$(row replicas)" = "replicas${TAB}2${TAB}3${TAB}differs" ]
    [ "$(row 'label app.kubernetes.io/version')" = "label app.kubernetes.io/version${TAB}1.4.0${TAB}1.5.0${TAB}differs" ]
    [ "$(row 'container[app].image')" = "container[app].image${TAB}registry.k8s.io/pause:3.9${TAB}registry.k8s.io/pause:3.10${TAB}differs" ]
    [ "$(row 'container[app].limits.memory')" = "container[app].limits.memory${TAB}64Mi${TAB}128Mi${TAB}differs" ]
    [ "$(row 'container[app].limits.cpu')" = "container[app].limits.cpu${TAB}-${TAB}-${TAB}same" ]
    [ "$(row 'container[app].requests.cpu')" = "container[app].requests.cpu${TAB}10m${TAB}10m${TAB}same" ]
    [ "$(row 'container[app].requests.memory')" = "container[app].requests.memory${TAB}16Mi${TAB}16Mi${TAB}same" ]
    [ "$(row 'container[app].env.LOG_LEVEL')" = "container[app].env.LOG_LEVEL${TAB}debug${TAB}info${TAB}differs" ]
    [ "$(row 'container[app].env.REGION')" = "container[app].env.REGION${TAB}eu${TAB}eu${TAB}same" ]
    [ "$(row 'container[app].env.ONLY_LEFT')" = "container[app].env.ONLY_LEFT${TAB}1${TAB}-${TAB}left-only" ]
    [ "$(row 'container[app].env.ONLY_RIGHT')" = "container[app].env.ONLY_RIGHT${TAB}-${TAB}1${TAB}right-only" ]
    [ "$(row 'container[app].envFrom')" = "container[app].envFrom${TAB}configmap/api-config${TAB}configmap/api-config${TAB}same" ]
    [ "$(row 'init[migrate].image')" = "init[migrate].image${TAB}busybox:1.36${TAB}busybox:1.36${TAB}same" ]
    [ "$(row serviceAccount)" = "serviceAccount${TAB}default${TAB}default${TAB}same" ]
    [ "$(row nodeSelector)" = "nodeSelector${TAB}-${TAB}-${TAB}same" ]
    [ "$(row tolerations)" = "tolerations${TAB}0${TAB}0${TAB}same" ]
    [[ "$(row strategy)" == "strategy${TAB}RollingUpdate (maxSurge=25%, maxUnavailable=25%)${TAB}"*"${TAB}same" ]] || false
    # image, replicas, version, memory limit, LOG_LEVEL, ONLY_LEFT, ONLY_RIGHT
    [ "${lines[${#lines[@]}-1]}" = "# 7 difference(s)" ]
    # Every data row has exactly 4 columns and a known status.
    ! printf '%s\n' "$output" | grep -v '^#' | awk -F'\t' 'NR > 1 && (NF != 4 || $4 !~ /^(same|differs|left-only|right-only)$/)' | grep -q . || false
}

@test "compare: secret and field references are shown, never resolved" {
    require_both
    run "$COMPARE" deploy/api -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 0 ]
    [ "$(row 'container[app].env.DB_PASSWORD')" = "container[app].env.DB_PASSWORD${TAB}<from secret api-db/password>${TAB}<from secret api-db/password>${TAB}same" ]
    [ "$(row 'container[app].env.POD_NAME')" = "container[app].env.POD_NAME${TAB}<fieldRef metadata.name>${TAB}<fieldRef metadata.name>${TAB}same" ]
}

@test "compare: 'kind name' form and plain mode by default when stdout is not a terminal" {
    require_both
    run "$COMPARE" deployment api -n "$NS" --with=kind-kli-lab
    [ "$status" -eq 0 ]
    [ "${lines[2]}" = "FIELD${TAB}LEFT${TAB}RIGHT${TAB}STATUS" ]
    [ "${lines[${#lines[@]}-1]}" = "# 7 difference(s)" ]
}

@test "compare: --with-namespace compares two namespaces, also inside one context" {
    require_both
    run "$COMPARE" deploy/api -n "$NS" --with kind-kli-test --with-namespace "$NS-b" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# left: kind-kli-test $NS/deployments/api" ]
    [ "${lines[1]}" = "# right: kind-kli-test $NS-b/deployments/api" ]
    [[ "$(row replicas)" == "replicas${TAB}2${TAB}1${TAB}differs" ]] || false
    [[ "$(row 'container[app].image')" == *"${TAB}left-only" ]] || false
    [[ "$(row 'container[pause].image')" == *"${TAB}right-only" ]] || false
    # Same context and same namespace: nothing to compare.
    run "$COMPARE" deploy/api -n "$NS" --with kind-kli-test --plain
    [ "$status" -eq 2 ]
    [ "${#lines[@]}" -eq 1 ]
}

@test "compare: identical objects report 0 difference(s), exit 0" {
    require_both
    run "$COMPARE" deploy/coredns -n kube-system --with kind-kli-test --with-namespace kube-system --plain
    [ "$status" -eq 2 ]
    run "$COMPARE" deploy/solo -n "$NS" --with kind-kli-test --with-namespace "$NS-b" --plain
    [ "$status" -eq 1 ]
    # coredns ships with kind: same manifest on both clusters.
    local a b
    a=$(kubectl --context kind-kli-test -n kube-system get deploy coredns -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.replicas}')
    b=$(kubectl --context kind-kli-lab -n kube-system get deploy coredns -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.replicas}')
    [[ "$a" == "$b" ]] || skip "coredns differs between the two kind clusters"
    run "$COMPARE" deploy/coredns -n kube-system --with kind-kli-lab --plain
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]}-1]}" = "# 0 difference(s)" ]
    ! printf '%s\n' "$output" | grep -v '^#' | awk -F'\t' 'NR > 1 && $4 != "same"' | grep -q . || false
}

# --- unreadable sides ---------------------------------------------------------

@test "compare: unknown context is one line naming the right side, exit 1" {
    require_both
    run "$COMPARE" deploy/api -n "$NS" --with no-such-context --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"right side"*"unknown context 'no-such-context'"* ]]
}

@test "compare: object missing on the right is one line naming that side, exit 1" {
    require_both
    run "$COMPARE" deploy/solo -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"right side (kind-kli-lab): deployments/solo not found in namespace $NS"* ]]
}

@test "compare: object missing on the left names the left side, exit 1" {
    require_both
    run "$COMPARE" sts/nope -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"left side (kind-kli-test): statefulsets/nope not found in namespace $NS"* ]]
}

@test "compare: an unreachable right cluster is one line, exit 1" {
    require_both
    # A context of its own pointing nowhere, in a throwaway kubeconfig.
    cat > "$BATS_TEST_TMPDIR/dead.yaml" <<'EOF'
apiVersion: v1
kind: Config
clusters:
  - name: dead
    cluster: {server: "https://127.0.0.1:1"}
users:
  - name: dead
    user: {token: none}
contexts:
  - name: dead
    context: {cluster: dead, user: dead}
EOF
    KUBECONFIG="$KUBECONFIG:$BATS_TEST_TMPDIR/dead.yaml" KLI_COMPARE_TIMEOUT=3 \
        run "$COMPARE" deploy/api -n "$NS" --with dead --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"right side (dead): cluster unreachable"* ]]
}

# --- read-only ----------------------------------------------------------------

@test "compare: only read verbs are sent, the right side only through --context" {
    require_both
    local before
    before=$(cksum "$KLI_TEST_KUBECONFIG" "$LAB_KUBECONFIG")
    with_kubectl_log run "$COMPARE" deploy/api -n "$NS" --with kind-kli-lab --plain
    [ "$status" -eq 0 ]
    [ -s "$KUBECTL_LOG" ]
    local verb
    for verb in apply patch delete edit create replace scale set annotate label rollout use-context set-context; do
        ! grep -q -- " $verb " "$KUBECTL_LOG" || { echo "sent: $verb"; cat "$KUBECTL_LOG"; return 1; }
    done
    ! grep -q 'use-context' "$KUBECTL_LOG" || false
    # Every call is a get or a kubeconfig read.
    ! grep -v -E '^ (--context [^ ]+ )?get | config (get-contexts|current-context|view) ' "$KUBECTL_LOG" | grep -q . || { cat "$KUBECTL_LOG"; return 1; }
    grep -q -- '^ --context kind-kli-lab get deployments api -n t-compare -o json --request-timeout=' "$KUBECTL_LOG"
    grep -q -- '^ get deployments api -n t-compare -o json --request-timeout=' "$KUBECTL_LOG"
    [ "$(kubectl config current-context)" = "kind-kli-test" ]
    [ "$(cksum "$KLI_TEST_KUBECONFIG" "$LAB_KUBECONFIG")" = "$before" ]
}

# --- interactive --------------------------------------------------------------

@test "compare: the screen shows both contexts, differences only by default, ctrl-a toggles" {
    require_both
    use_fzf_fake
    run on_tty "$COMPARE" deploy/api -n "$NS" --with kind-kli-lab
    [ "$status" -eq 0 ]
    local args="$FZF_FAKE_DIR/call-1.args" rows="$FZF_FAKE_DIR/call-1.stdin"
    [ -f "$args" ]
    grep -q -- '--header-label= COMPARE deployments/api — DIFFERENCES ONLY ' "$args"
    grep -q "left   kind-kli-test  $NS/deployments/api" "$args"
    grep -q "right  kind-kli-lab  $NS/deployments/api" "$args"
    grep -q '7 difference(s)' "$args"
    grep -q 'ctrl-a:transform(' "$args"
    grep -q 'esc: return' "$args"
    [ "$(grep -c . "$rows")" -eq 7 ]
    grep -q 'container\[app\].image' "$rows"
    grep -q '<-  container\[app\].env.ONLY_LEFT' "$rows"
    grep -q -- '->  container\[app\].env.ONLY_RIGHT' "$rows"
    ! grep -q 'env.REGION' "$rows" || false
    # Differing rows are coloured.
    grep -q "$(printf '\033\\[33m')  !=  replicas" "$rows"
}

@test "compare: the toggle callback switches lists and the preview shows full values" {
    command -v jq >/dev/null || skip "jq not installed"
    local d="$BATS_TEST_TMPDIR/state-dir"
    mkdir -p "$d"
    echo diff > "$d/mode"; echo deployments/api > "$d/target"
    echo ctx-a > "$d/left.ctx"; echo ctx-b > "$d/right.ctx"
    echo "kubectl get x" > "$d/left.cmd"; echo "kubectl --context ctx-b get x" > "$d/right.cmd"
    printf 'replicas\t2\t3\tdiffers\n' > "$d/diff.tsv"
    printf 'replicas\t2\t3\tdiffers\nserviceAccount\tdefault\tdefault\tsame\n' > "$d/all.tsv"
    run "$COMPARE" --toggle "$d"
    [ "$status" -eq 0 ]
    [[ "$output" == "reload(cat $d/all.txt)+change-header-label( COMPARE deployments/api — ALL FIELDS )"* ]] || false
    [ "$(cat "$d/mode")" = "all" ]
    run "$COMPARE" --preview "$d" 1
    [[ "$output" == *"serviceAccount"*"ctx-a"*"default"*"ctx-b"*"kubectl --context ctx-b get x"* ]] || false
    run "$COMPARE" --toggle "$d"
    [[ "$output" == "reload(cat $d/diff.txt)+change-header-label( COMPARE deployments/api — DIFFERENCES ONLY )"* ]] || false
    [ "$(cat "$d/mode")" = "diff" ]
}

@test "compare: identical rows are dimmed and all shown when nothing differs" {
    require_both
    use_fzf_fake
    local a b
    a=$(kubectl --context kind-kli-test -n kube-system get deploy coredns -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.replicas}')
    b=$(kubectl --context kind-kli-lab -n kube-system get deploy coredns -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.replicas}')
    [[ "$a" == "$b" ]] || skip "coredns differs between the two kind clusters"
    run on_tty "$COMPARE" deploy/coredns -n kube-system --with kind-kli-lab
    [ "$status" -eq 0 ]
    grep -q -- 'ALL FIELDS' "$FZF_FAKE_DIR/call-1.args"
    grep -q 'identical on the compared fields' "$FZF_FAKE_DIR/call-1.args"
    grep -q "$(printf '\033\\[90m')  ==  replicas" "$FZF_FAKE_DIR/call-1.stdin"
}

@test "compare: without --with on a terminal the other context is picked from a list" {
    require_both
    use_fzf_fake
    fzf_answer "kind-kli-lab"
    run on_tty "$COMPARE" deploy/api -n "$NS"
    [ "$status" -eq 0 ]
    # The picker lists the other contexts only.
    grep -q -x 'kind-kli-lab' "$FZF_FAKE_DIR/call-1.stdin"
    ! grep -q -x 'kind-kli-test' "$FZF_FAKE_DIR/call-1.stdin" || false
    grep -q 'left: kind-kli-test' "$FZF_FAKE_DIR/call-1.args"
    # Then the comparison screen opens against the picked context.
    grep -q "right  kind-kli-lab  $NS/deployments/api" "$FZF_FAKE_DIR/call-2.args"
    [ "$(kubectl config current-context)" = "kind-kli-test" ]
}

@test "compare: esc in the context picker exits 0 without comparing" {
    require_both
    use_fzf_fake
    run on_tty "$COMPARE" deploy/api -n "$NS"
    [ "$status" -eq 0 ]
    [ -f "$FZF_FAKE_DIR/call-1.args" ]
    [ ! -f "$FZF_FAKE_DIR/call-2.args" ]
}
