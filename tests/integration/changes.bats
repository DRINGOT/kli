#!/usr/bin/env bats
# kli-changes against the kind test cluster. Everything it needs is created
# here in namespace t-changes; shared fixtures are only read.

load ../lib/helpers

NS=t-changes

kind_ready() {
    command -v kubectl >/dev/null && assert_kind_context 2>/dev/null && \
        kubectl get ns default --request-timeout=5s >/dev/null 2>&1
}

rs_count_is() { [ "$(kubectl get rs -n "$NS" -l app=web -o name 2>/dev/null | wc -l | tr -d ' ')" = "$1" ]; }

setup_file() {
    kind_ready || return 0
    kubectl delete ns "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
    kubectl apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata: {name: t-changes}
---
apiVersion: v1
kind: ConfigMap
metadata: {name: app-config, namespace: t-changes}
data: {MODE: "blue"}
---
apiVersion: v1
kind: Secret
metadata: {name: app-secret, namespace: t-changes}
stringData: {password: "s3cr3t-value-xyz"}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: web, namespace: t-changes}
spec:
  replicas: 1
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
        - name: app
          image: registry.k8s.io/pause:3.9
          envFrom:
            - configMapRef: {name: app-config}
          env:
            - name: DB_PASSWORD
              valueFrom: {secretKeyRef: {name: app-secret, key: password}}
            - name: API_TOKEN
              value: tok-initial-111
---
# No Argo controller runs here: the ReplicaSets a controller would create are
# written by hand below, once the Rollout has a uid.
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata: {name: ro, namespace: t-changes}
spec:
  replicas: 0
  selector: {matchLabels: {app: ro}}
  template:
    metadata: {labels: {app: ro}}
    spec:
      containers:
        - name: app
          image: busybox:1.36
YAML
    kubectl rollout status deployment/web -n "$NS" --timeout=120s >/dev/null 2>&1
    # busybox exits at once: the new pod never gets Ready, which is fine here,
    # only the ReplicaSets matter.
    kubectl set image deployment/web -n "$NS" app=busybox:1.36 >/dev/null
    wait_for 30 rs_count_is 2
    kubectl set env deployment/web -n "$NS" LOG_LEVEL=debug API_TOKEN=tok-rotated-222 >/dev/null
    wait_for 30 rs_count_is 3
    # API times have a 1 s resolution: on a fast cluster the steps above can
    # end in the second the ConfigMap was created, and an edit in that same
    # second is indistinguishable from the creation.
    sleep 2
    kubectl patch configmap app-config -n "$NS" --type merge -p '{"data":{"MODE":"green"}}' >/dev/null

    local uid
    uid=$(kubectl get rollout ro -n "$NS" -o jsonpath='{.metadata.uid}')
    local rev image
    for rev in 1 2; do
        image="registry.k8s.io/pause:3.9"; [ "$rev" = 2 ] && image="busybox:1.36"
        kubectl apply -f - >/dev/null <<YAML
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: ro-rev$rev
  namespace: $NS
  labels: {app: ro}
  annotations: {rollout.argoproj.io/revision: "$rev"}
  ownerReferences:
    - {apiVersion: argoproj.io/v1alpha1, kind: Rollout, name: ro, uid: $uid, controller: true}
spec:
  replicas: 0
  selector: {matchLabels: {app: ro, rev: "r$rev"}}
  template:
    metadata: {labels: {app: ro, rev: "r$rev"}}
    spec:
      containers:
        - name: app
          image: $image
YAML
    done
}

teardown_file() {
    kind_ready || return 0
    kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
    return 0
}

setup() {
    setup_kli_env
    TAB=$(printf '\t')
    CHANGES="$KLI_ROOT/libexec/kli-changes"
}

# Rows of one TYPE, without the TIME and AGE columns.
rows_of() { printf '%s\n' "$output" | awk -F'\t' -v t="$1" '$3 == t { print $4 "\t" $5 }'; }

# Run a command with a terminal as stdout (BSD and util-linux script differ).
# stdin is a pipe held open until the command ends: script(1) hangs up its
# child when its own stdin reaches end of file.
with_tty() {
    local fifo="$BATS_TEST_TMPDIR/tty-in" out="$BATS_TEST_TMPDIR/tty-out" rcf="$BATS_TEST_TMPDIR/tty-rc" i=0
    mkfifo "$fifo"
    if [[ "$(uname)" == "Darwin" ]]; then
        cat "$fifo" 3>&- | { TERM=xterm-256color script -q /dev/null "$@" > "$out" 2>&1; echo $? > "$rcf"; } 3>&- &
    else
        cat "$fifo" 3>&- | { TERM=xterm-256color script -qec "$(printf '%q ' "$@")" /dev/null > "$out" 2>&1; echo $? > "$rcf"; } 3>&- &
    fi
    exec 9> "$fifo"
    # `wait` would wait for cat too, and cat only ends once fd 9 is closed.
    until [[ -s "$rcf" ]]; do
        i=$((i + 1)); (( i > 300 )) && break
        sleep 0.2
    done
    exec 9>&-
    wait
    cat "$out"
    return "$(cat "$rcf" 2>/dev/null || echo 99)"
}

# --- pure functions ---

@test "changes: --since parsing" {
    KLI_SOURCE_ONLY=1 source "$CHANGES"
    [ "$(changes_since_seconds 5m)" = 300 ]
    [ "$(changes_since_seconds 3h)" = 10800 ]
    [ "$(changes_since_seconds 7d)" = 604800 ]
    ! changes_since_seconds 7 || false
    ! changes_since_seconds d || false
    ! changes_since_seconds 0h || false
    ! changes_since_seconds 3x
}

@test "changes: kind aliases" {
    KLI_SOURCE_ONLY=1 source "$CHANGES"
    [ "$(changes_resource deploy | cut -f1)" = deployments ]
    [ "$(changes_resource Deployment | cut -f3)" = Deployment ]
    [ "$(changes_resource sts | cut -f1)" = statefulsets ]
    [ "$(changes_resource ds | cut -f2)" = daemonset ]
    [ "$(changes_resource rollout | cut -f1)" = rollouts.argoproj.io ]
    [ "$(changes_resource po | cut -f3)" = Pod ]
    ! changes_resource service
}

@test "changes: preview decodes the full detail of one row" {
    KLI_SOURCE_ONLY=1 source "$CHANGES"
    printf '1\t2026-01-01T00:00:00Z\t5m\tDEPLOY\trevision 2\tshort\trevision 2  replicaset/x\\nimage app: a -> b\\npath C:\\\\tmp\n' > "$BATS_TEST_TMPDIR/rows"
    run changes_preview "$BATS_TEST_TMPDIR/rows" 1
    [ "$status" -eq 0 ]
    [[ "$output" == *"DEPLOY"*"5m ago"* ]] || false
    [[ "$output" == *"  image app: a -> b"* ]] || false
    [[ "$output" == *'path C:\tmp'* ]] || false
    run changes_preview "$BATS_TEST_TMPDIR/rows" 9
    [ -z "$output" ]
}

@test "changes: help, missing target, bad kind, bad --since" {
    run "$CHANGES" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: kli-changes <kind>/<name>"* ]] || false
    run "$CHANGES"
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    run "$CHANGES" service/web
    [ "$status" -eq 1 ]
    [[ "$output" == *"unsupported kind 'service'"* ]] || false
    run "$CHANGES" deploy/web --since 3x
    [ "$status" -eq 1 ]
    [[ "$output" == *"--since takes"* ]]
}

@test "changes: without jq, one line and exit 1" {
    KLI_NO_JQ=1 run "$CHANGES" deploy/web -n "$NS"
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"jq is required"* ]]
}

@test "changes: unreachable cluster gives one line and exit 1" {
    cat > "$BATS_TEST_TMPDIR/kc" <<'KC'
apiVersion: v1
kind: Config
clusters: [{name: dead, cluster: {server: "https://127.0.0.1:1"}}]
users: [{name: nobody, user: {token: none}}]
contexts: [{name: kind-dead, context: {cluster: dead, user: nobody}}]
current-context: kind-dead
KC
    KUBECONFIG="$BATS_TEST_TMPDIR/kc" run "$CHANGES" deploy/web -n default
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"cannot reach the cluster"* ]]
}

# --- kind ---

@test "changes: revisions newest first, with what differs" {
    require_kind
    run "$CHANGES" deployment/web -n "$NS"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# $NS/deployment/web on kind-kli-test, last 7d" ]
    [ "${lines[1]}" = "TIME${TAB}AGE${TAB}TYPE${TAB}WHAT${TAB}DETAIL" ]
    local deploys
    deploys=$(rows_of DEPLOY)
    [ "$(printf '%s\n' "$deploys" | cut -f1 | tr '\n' ',')" = "revision 3,revision 2,revision 1," ]
    [ "$(printf '%s\n' "$deploys" | sed -n '3p')" = "revision 1${TAB}initial" ]
    [ "$(printf '%s\n' "$deploys" | sed -n '2p')" = "revision 2${TAB}image app: registry.k8s.io/pause:3.9 -> busybox:1.36" ]
    [[ "$(printf '%s\n' "$deploys" | sed -n '1p')" == *"env +LOG_LEVEL"* ]] || false
    [[ "$(printf '%s\n' "$deploys" | sed -n '1p')" == *"env API_TOKEN: <changed>"* ]] || false
    # TIME is RFC 3339 UTC, AGE a short relative age; rows are in descending time order.
    local times
    times=$(printf '%s\n' "$output" | sed '1,2d' | cut -f1)
    ! printf '%s\n' "$times" | grep -qv '^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]*Z$' || false
    [ "$times" = "$(printf '%s\n' "$times" | sort -r)" ]
    ! printf '%s\n' "$output" | sed '1,2d' | cut -f2 | grep -qv '^[0-9][0-9]*[smhd]$'
}

@test "changes: ConfigMap is 'updated', Secret is 'created', no secret value leaks" {
    require_kind
    run "$CHANGES" deploy/web -n "$NS"
    [ "$status" -eq 0 ]
    local cfg
    cfg=$(rows_of CONFIG)
    [[ "$cfg" == *"configmap/app-config updated${TAB}by kubectl-patch"* ]] || false
    [[ "$cfg" == *"secret/app-secret created"* ]] || false
    [ "$(printf '%s\n' "$cfg" | wc -l | tr -d ' ')" -eq 2 ]
    [[ "$output" != *"s3cr3t-value-xyz"* ]] || false
    [[ "$output" != *"$(printf '%s' 's3cr3t-value-xyz' | openssl base64 -A)"* ]] || false
    [[ "$output" != *"tok-initial-111"* ]] || false
    [[ "$output" != *"tok-rotated-222"* ]]
}

@test "changes: --since drops old entries but keeps the latest revision" {
    require_kind
    KLI_NOW=$(( $(date +%s) + 31536000 )) run "$CHANGES" deploy/web -n "$NS" --since 1m
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 3 ]
    [ "${lines[0]}" = "# $NS/deployment/web on kind-kli-test, last 1m" ]
    [[ "${lines[2]}" == *"${TAB}DEPLOY${TAB}revision 3${TAB}"* ]] || false
    [[ "${lines[2]}" == *"${TAB}365d${TAB}"* ]]
}

@test "changes: KLI_NOW fixes the ages" {
    require_kind
    local created
    created=$(kubectl get secret app-secret -n "$NS" -o jsonpath='{.metadata.creationTimestamp}')
    # 2h after 2000-01-01 would be useless: take "now" from the object itself via jq.
    local epoch
    epoch=$(jq -rn --arg t "$created" '$t | fromdateiso8601')
    KLI_NOW=$((epoch + 7200)) run "$CHANGES" deploy/web -n "$NS" --since 1w
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "^${created}${TAB}2h${TAB}CONFIG${TAB}secret/app-secret created"
}

@test "changes: a pod resolves to the timeline of its deployment" {
    require_kind
    local pod now
    pod=$(kubectl get pods -n "$NS" -l app=web -o jsonpath='{.items[0].metadata.name}')
    [ -n "$pod" ]
    now=$(date +%s)
    KLI_NOW=$now run "$CHANGES" deploy/web -n "$NS"
    [ "$status" -eq 0 ]
    local want_head="${lines[0]}" want
    # Events keep coming between two runs: compare the stable rows.
    want=$(printf '%s\n' "$output" | grep -E "${TAB}(DEPLOY|CONFIG)${TAB}")
    KLI_NOW=$now run "$CHANGES" "pod/$pod" -n "$NS"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "$want_head" ]
    [ "$(printf '%s\n' "$output" | grep -E "${TAB}(DEPLOY|CONFIG)${TAB}")" = "$want" ]
    KLI_NOW=$now run "$CHANGES" pods "$pod" -n "$NS"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "$want_head" ]
}

@test "changes: events of the workload are collapsed per reason" {
    require_kind
    run "$CHANGES" deploy/web -n "$NS"
    [ "$status" -eq 0 ]
    local ev
    ev=$(rows_of EVENT)
    # Three ReplicaSets were scaled up: one row, with the count.
    [ "$(printf '%s\n' "$ev" | grep -c '^ScalingReplicaSet deployment')" -eq 1 ]
    printf '%s\n' "$ev" | grep -Eq '^ScalingReplicaSet deployment x[0-9]+'"${TAB}"'web: Scaled '
}

@test "changes: warning events are labelled WARN (crashloop fixture)" {
    require_kind
    run "$CHANGES" deploy/crasher -n crashloop
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# crashloop/deployment/crasher on kind-kli-test, last 7d" ]
    printf '%s\n' "$output" | grep -Eq "${TAB}WARN${TAB}BackOff pod x[0-9]+${TAB}crasher-"
    printf '%s\n' "$output" | grep -q "${TAB}DEPLOY${TAB}revision 1${TAB}initial"
}

@test "changes: Rollout revisions come from its ReplicaSets" {
    require_kind
    run "$CHANGES" rollout/ro -n "$NS"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# $NS/rollout/ro on kind-kli-test, last 7d" ]
    [ "$(rows_of DEPLOY | sed -n '1p')" = "revision 2${TAB}image app: registry.k8s.io/pause:3.9 -> busybox:1.36" ]
    [ "$(rows_of DEPLOY | sed -n '2p')" = "revision 1${TAB}initial" ]
}

@test "changes: DaemonSet revisions come from ControllerRevisions" {
    require_kind
    run "$CHANGES" ds/kube-proxy -n kube-system --since 52w
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "${TAB}DEPLOY${TAB}revision 1${TAB}initial" || false
    printf '%s\n' "$output" | grep -q "${TAB}CONFIG${TAB}configmap/kube-proxy "
}

@test "changes: nothing recorded is one comment line and exit 0" {
    require_kind
    # The fixture Rollout has no controller, hence no ReplicaSet and no event.
    run "$CHANGES" rollout/canary-demo -n rollouts --since 1m
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 2 ]
    [ "${lines[1]}" = "# nothing recorded in the last 1m" ]
}

@test "changes: unknown object gives one line and exit 1" {
    require_kind
    run "$CHANGES" deploy/does-not-exist -n "$NS"
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [ "$output" = "kli-changes: deployment/does-not-exist not found in namespace $NS." ]
    run "$CHANGES" pod/does-not-exist -n no-such-namespace
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
}

@test "changes: interactive screen lists the same rows, esc exits 0" {
    require_kind
    command -v script >/dev/null || skip "script(1) not available"
    use_fzf_fake
    run with_tty "$CHANGES" deploy/web -n "$NS"
    [ "$status" -eq 0 ]
    [ -s "$FZF_FAKE_DIR/call-1.stdin" ]
    local shown
    shown=$(strip_ansi < "$FZF_FAKE_DIR/call-1.stdin")
    [[ "$shown" == *"DEPLOY  revision 2"*"image app: registry.k8s.io/pause:3.9 -> busybox:1.36"* ]] || false
    [[ "$shown" == *"CONFIG  configmap/app-config updated"* ]] || false
    # TYPE is coloured: DEPLOY cyan, CONFIG blue.
    grep -q "$(printf '\033\\[36mDEPLOY')" "$FZF_FAKE_DIR/call-1.stdin"
    grep -q "$(printf '\033\\[34mCONFIG')" "$FZF_FAKE_DIR/call-1.stdin"
    grep -q -- "--preview-row" "$FZF_FAKE_DIR/call-1.args"
    grep -q "WHAT CHANGED — $NS/deployment/web" "$FZF_FAKE_DIR/call-1.args"
    ! grep -q "s3cr3t-value-xyz" "$FZF_FAKE_DIR/call-1.stdin"
}
