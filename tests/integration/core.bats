#!/usr/bin/env bats
# Prod safety, mutation review, audit and custom actions against kind.

load ../lib/helpers

T=$'\t'

NS="t-core"

setup_file() {
    assert_kind_context || return 0
    kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
    kubectl -n "$NS" apply -f - >/dev/null <<YAML
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 1
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      terminationGracePeriodSeconds: 0
      containers: [{name: app, image: registry.k8s.io/pause:3.9}]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: managed
  annotations:
    argocd.argoproj.io/tracking-id: "shop:apps/Deployment:$NS/managed"
spec:
  replicas: 1
  selector: {matchLabels: {app: managed}}
  template:
    metadata: {labels: {app: managed}}
    spec:
      terminationGracePeriodSeconds: 0
      containers: [{name: app, image: registry.k8s.io/pause:3.9}]
YAML
    kubectl -n "$NS" rollout status deployment/web --timeout=90s >/dev/null
}

teardown_file() {
    assert_kind_context || return 0
    kubectl delete namespace "$NS" --wait=false >/dev/null 2>&1 || true
}

setup() {
    setup_kli_env
    require_kind
}

replicas() { kubectl -n "$NS" get deployment "$1" -o jsonpath='{.spec.replicas}'; }
mkcm() { kubectl -n "$NS" create configmap "$1" --from-literal=k=v >/dev/null; }

# --- F01 ---
@test "F01: prod banner on a context matched by config, none otherwise" {
    run "$KLI" -n "$NS" --resource deployments --instance web --action get
    [ "$status" -eq 0 ]
    [[ "$output" != *"PROD"* ]] || false
    write_config 'prod_patterns=kind-kli-*'
    run "$KLI" -n "$NS" --resource deployments --instance web --action get
    [ "$status" -eq 0 ]
    [[ "$output" == *"PROD · kind-kli-test"* ]] || false
}

@test "F01: every screen of the explorer carries the PROD label" {
    use_fzf_fake
    write_config 'prod_patterns=kind-kli-*'
    fzf_answer "  COMMAND EXPLORER" "$NS" "get            List" "deployments" "web" "table"
    run "$KLI" </dev/null
    local f n=0
    for f in "$FZF_FAKE_DIR"/call-*.args; do
        grep -q 'PROD · kind-kli-test' "$f" || { echo "no PROD label in $f"; cat "$f"; return 1; }
        n=$((n + 1))
    done
    [ "$n" -ge 6 ]
    grep -q 'PROD · kind-kli-test' <<< "$(grep -E -- '--header(-label)?=' "$FZF_FAKE_DIR/call-1.args")"
}

# --- F02 ---
@test "F02: --readonly hides mutating verbs from the action menu" {
    use_fzf_fake
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web </dev/null
    local menu="$FZF_FAKE_DIR/call-1.stdin"
    grep -q '^get ' "$menu"
    grep -q '^describe ' "$menu"
    grep -q '^logs ' "$menu"
    local v
    for v in edit delete scale exec debug port-forward rollout; do
        ! grep -q "^$v " "$menu" || { echo "mutating verb offered: $v"; return 1; }
    done
}

@test "F02: without --readonly the same menu offers mutations" {
    use_fzf_fake
    run "$KLI" -n "$NS" --resource deployments --instance web </dev/null
    grep -q '^delete ' "$FZF_FAKE_DIR/call-1.stdin"
    grep -q '^edit ' "$FZF_FAKE_DIR/call-1.stdin"
}

@test "F02: direct mutating invocations are refused with exit 3" {
    local action
    for action in delete scale edit exec port-forward debug; do
        run "$KLI" --readonly -n "$NS" --resource deployments --instance web --action "$action" --replicas 3 <<< "y"
        [ "$status" -eq 3 ] || { echo "$action: status $status"; echo "$output"; return 1; }
        [[ "$output" == *"Refused"* ]] || false
    done
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web --action rollout --sub restart <<< "y"
    [ "$status" -eq 3 ]
    [ "$(replicas web)" = "1" ]
    kubectl -n "$NS" get deployment web >/dev/null
}

@test "F02: read-only still allows reads, including rollout status" {
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web --action rollout --sub status
    [ "$status" -eq 0 ]
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web --action describe
    [ "$status" -eq 0 ]
}

@test "F02: readonly_contexts config is enforced" {
    write_config 'readonly_contexts=kind-*'
    run "$KLI" -n "$NS" --resource deployments --instance web --action delete <<< "y"
    [ "$status" -eq 3 ]
    kubectl -n "$NS" get deployment web >/dev/null
}

# --- F03 ---
@test "F03: non-prod delete proceeds on y" {
    mkcm del-y
    run "$KLI" -n "$NS" --resource configmaps --instance del-y --action delete <<< "y"
    [ "$status" -eq 0 ]
    ! kubectl -n "$NS" get configmap del-y >/dev/null 2>&1 || false
}

@test "F03: prod delete aborts on y or a wrong name" {
    mkcm del-prod
    write_config 'prod_patterns=kind-kli-*'
    run "$KLI" -n "$NS" --resource configmaps --instance del-prod --action delete <<< "y"
    [ "$status" -eq 1 ]
    run "$KLI" -n "$NS" --resource configmaps --instance del-prod --action delete <<< "del-pord"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cancelled"* ]] || false
    kubectl -n "$NS" get configmap del-prod >/dev/null
}

@test "F03: prod delete proceeds when the resource name is typed" {
    mkcm del-typed
    write_config 'prod_patterns=kind-kli-*'
    run "$KLI" -n "$NS" --resource configmaps --instance del-typed --action delete <<< "del-typed"
    [ "$status" -eq 0 ]
    ! kubectl -n "$NS" get configmap del-typed >/dev/null 2>&1 || false
}

# --- F04 ---
@test "F04: scale shows a diff and changes nothing when declined" {
    run "$KLI" -n "$NS" --resource deployments --instance web --action scale --replicas 3 <<< "n"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Pending change"* ]] || false
    [[ "$output" == *"-  replicas: 1"* ]] || false
    [[ "$output" == *"+  replicas: 3"* ]] || false
    [ "$(replicas web)" = "1" ]
}

@test "F04: scale applies after confirmation and is a no-op at the same count" {
    run "$KLI" -n "$NS" --resource deployments --instance web --action scale --replicas 2 <<< "y"
    [ "$status" -eq 0 ]
    [ "$(replicas web)" = "2" ]
    run "$KLI" -n "$NS" --resource deployments --instance web --action scale --replicas 2 <<< "y"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Nothing to do"* ]] || false
    kubectl -n "$NS" scale deployment web --replicas=1 >/dev/null
}

@test "F04: edit works on a copy, shows the diff, applies only on confirmation" {
    local editor="$BATS_TEST_TMPDIR/editor.sh"
    printf '%s\n' '#!/usr/bin/env bash' \
        'sed "s/^  revisionHistoryLimit: .*/  revisionHistoryLimit: 3/" "$1" > "$1.new" && mv "$1.new" "$1"' > "$editor"
    chmod +x "$editor"
    local before; before=$(kubectl -n "$NS" get deployment web -o jsonpath='{.spec.revisionHistoryLimit}')
    [ "$before" != "3" ]

    EDITOR="$editor" run "$KLI" -n "$NS" --resource deployments --instance web --action edit <<< "n"
    [ "$status" -eq 1 ]
    [[ "$output" == *"+  revisionHistoryLimit: 3"* ]] || false
    [ "$(kubectl -n "$NS" get deployment web -o jsonpath='{.spec.revisionHistoryLimit}')" = "$before" ]

    EDITOR="$editor" run "$KLI" -n "$NS" --resource deployments --instance web --action edit <<< "y"
    [ "$status" -eq 0 ]
    [ "$(kubectl -n "$NS" get deployment web -o jsonpath='{.spec.revisionHistoryLimit}')" = "3" ]
}

@test "F04: edit without changes applies nothing" {
    EDITOR=true run "$KLI" -n "$NS" --resource deployments --instance web --action edit <<< "y"
    [ "$status" -eq 0 ]
    [[ "$output" == *"No changes made"* ]] || false
}

@test "F04: rollout undo previews the rollback and changes nothing when declined" {
    kubectl -n "$NS" set env deployment/web KLI_REV=2 >/dev/null
    kubectl -n "$NS" rollout status deployment/web --timeout=90s >/dev/null
    run "$KLI" -n "$NS" --resource deployments --instance web --action rollout --sub undo <<< "n"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Pending change"* ]] || false
    # The rollback removes the variable: it must show as a removed line.
    printf '%s\n' "$output" | strip_ansi | grep -q -E '^  -.*KLI_REV'
    [ "$(kubectl -n "$NS" get deployment web -o jsonpath='{.spec.template.spec.containers[0].env[0].name}')" = "KLI_REV" ]
}

# --- F05 ---
@test "F05: executed actions are appended to the audit log with their exit code" {
    run "$KLI" -n "$NS" --resource deployments --instance web --action get
    run "$KLI" -n "$NS" --resource deployments --instance no-such-thing --action describe
    local log="$KLI_STATE_DIR/audit.log"
    [ "$(wc -l < "$log" | tr -d ' ')" -eq 2 ]
    awk -F'\t' 'NR==1{exit !($2=="kind-kli-test" && $3=="t-core" && $4=="0" && $5=="kubectl get deployments web -n t-core")}' "$log"
    awk -F'\t' 'NR==2{exit !($4!="0" && $5 ~ /^kubectl describe deployments no-such-thing/)}' "$log"
}

@test "F05: declined mutations are not logged as executed" {
    run "$KLI" -n "$NS" --resource deployments --instance web --action scale --replicas 4 <<< "n"
    [ ! -s "$KLI_STATE_DIR/audit.log" ]
}

# --- F44 ---
@test "F44: ArgoCD-managed objects trigger the GitOps warning and abort by default" {
    run "$KLI" -n "$NS" --resource deployments --instance managed --action scale --replicas 2 <<< "y"
    [ "$status" -eq 1 ]
    [[ "$output" == *"managed by ArgoCD (app"*"shop"* ]] || false
    [[ "$output" == *"reverted on next sync"* ]] || false
    [[ "$output" == *"Change it in Git instead"* ]] || false
    [ "$(replicas managed)" = "1" ]
}

@test "F44: explicit override lets the live change through" {
    run "$KLI" -n "$NS" --resource deployments --instance managed --action scale --replicas 2 <<< $'override\ny'
    [ "$status" -eq 0 ]
    [ "$(replicas managed)" = "2" ]
    kubectl -n "$NS" scale deployment managed --replicas=1 >/dev/null
}

@test "F44: warning also guards delete and edit, and the fixture is detected" {
    run "$KLI" -n "$NS" --resource deployments --instance managed --action delete <<< "y"
    [ "$status" -eq 1 ]
    [[ "$output" == *"managed by ArgoCD"* ]] || false
    EDITOR=true run "$KLI" -n "$NS" --resource deployments --instance managed --action edit <<< "n"
    [[ "$output" == *"managed by ArgoCD"* ]] || false
    kubectl -n "$NS" get deployment managed >/dev/null
    run "$KLI" -n argocd-managed --resource deployments --instance gitops-app --action scale --replicas 2 <<< "n"
    [[ "$output" == *"managed by ArgoCD (app"*"shop"* ]] || false
}

@test "F44: unmanaged objects get no warning, and a missing Application CRD is silent" {
    run "$KLI" -n argocd-managed --resource deployments --instance unmanaged --action scale --replicas 1 <<< "n"
    [[ "$output" != *"ArgoCD"* ]] || false
    [[ "$output" != *"error"* && "$output" != *"NotFound"* ]]
}

# --- F48 ---
write_actions() {
    mkdir -p "$KLI_CONFIG_DIR/actions.d"
    printf '%s\n' 'name=images' 'description=List container images' 'resource=deployments' \
        "command=kubectl get deployment {name} -n {ns} -o jsonpath={.spec.template.spec.containers[*].image}" \
        'mutating=false' > "$KLI_CONFIG_DIR/actions.d/images.action"
    printf '%s\n' 'name=annotate' 'description=Stamp an annotation' 'resource=deployments' \
        'command=kubectl annotate deployment {name} -n {ns} kli-test/stamp=1 --overwrite' \
        'mutating=true' > "$KLI_CONFIG_DIR/actions.d/annotate.action"
}

@test "F48: custom actions appear in the action menu and run" {
    write_actions
    use_fzf_fake
    run "$KLI" -n "$NS" --resource deployments --instance web </dev/null
    grep -q '^+images .*\[custom\]' "$FZF_FAKE_DIR/call-1.stdin"
    grep -q '^+annotate ' "$FZF_FAKE_DIR/call-1.stdin"
    run "$KLI" -n "$NS" --resource deployments --instance web --action +images
    [ "$status" -eq 0 ]
    [[ "$output" == *"registry.k8s.io/pause:3.9"* ]] || false
    grep -q 'kubectl get deployment web -n t-core' "$KLI_STATE_DIR/audit.log"
}

@test "F48: a Role name with shell syntax is passed as one argument, never run" {
    # RBAC names only need to be a path segment: ';' and '$(...)' are legal.
    local evil='x;touch kli-pwn;$(touch kli-pwn2)'
    kubectl -n "$NS" create role "$evil" --verb=get --resource=pods >/dev/null
    mkdir -p "$KLI_CONFIG_DIR/actions.d"
    printf '%s\n' 'name=show' 'resource=roles' 'command=printf "[%s]\n" {name}' 'mutating=false' \
        > "$KLI_CONFIG_DIR/actions.d/show.action"
    cd "$BATS_TEST_TMPDIR"
    run "$KLI" -n "$NS" --resource roles --instance "$evil" --action +show
    kubectl -n "$NS" delete role "$evil" >/dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"[$evil]"* ]] || false
    [ ! -e kli-pwn ] && [ ! -e kli-pwn2 ]
}

@test "F48: mutating custom actions are hidden and refused in read-only mode" {
    write_actions
    use_fzf_fake
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web </dev/null
    grep -q '^+images ' "$FZF_FAKE_DIR/call-1.stdin"
    ! grep -q '^+annotate ' "$FZF_FAKE_DIR/call-1.stdin" || false
    run "$KLI" --readonly -n "$NS" --resource deployments --instance web --action +annotate <<< "y"
    [ "$status" -eq 3 ]
    [ -z "$(kubectl -n "$NS" get deployment web -o jsonpath='{.metadata.annotations.kli-test/stamp}')" ]
}

@test "F48: mutating custom actions obey prod confirmation" {
    write_actions
    write_config 'prod_patterns=kind-kli-*'
    run "$KLI" -n "$NS" --resource deployments --instance web --action +annotate <<< "y"
    [ "$status" -eq 1 ]
    [ -z "$(kubectl -n "$NS" get deployment web -o jsonpath='{.metadata.annotations.kli-test/stamp}')" ]
    run "$KLI" -n "$NS" --resource deployments --instance web --action +annotate <<< "web"
    [ "$status" -eq 0 ]
    [ "$(kubectl -n "$NS" get deployment web -o jsonpath='{.metadata.annotations.kli-test/stamp}')" = "1" ]
}

# --- F06 ---
@test "F06: prod session prompt appears once the delay has passed" {
    use_fzf_fake
    write_config 'prod_patterns=kind-kli-*' 'prod_session_minutes=1'
    printf 'kind-kli-test\t%s\n' "$(( $(date +%s) - 61 ))" > "$KLI_STATE_DIR/prod-session"
    run "$KLI" <<< "n"
    [[ "$output" == *"PROD session: more than 1 min on kind-kli-test"* ]] || false
}

@test "F06: no prompt before the delay" {
    use_fzf_fake
    write_config 'prod_patterns=kind-kli-*' 'prod_session_minutes=1'
    run "$KLI" </dev/null
    [[ "$output" != *"PROD session"* ]] || false
}

# --- Refresh loop (v0.2 defect: orphaned curl loop) ---
live_procs() { pgrep -f "$KLI_ROOT/libexec/$1" | wc -l | tr -d ' '; }
no_procs() { [ "$(live_procs "$1")" -eq 0 ]; }

refresh_loop_dies_on_interrupt() {
    local mod="$1" pid
    shift
    use_fzf_fake
    export FZF_FAKE_SLEEP=60
    # Job control gives the screen its own process group, so the signal hits
    # the script, fzf and the loop together, as Ctrl+C in a terminal does.
    set -m
    "$KLI_ROOT/libexec/$mod" "$@" >/dev/null 2>&1 &
    pid=$!
    set +m
    wait_for 15 test -e "$FZF_FAKE_DIR/call-1.args"
    [ "$(live_procs "$mod")" -ge 2 ]
    kill -INT -- "-$pid"
    wait_for 10 no_procs "$mod" || {
        echo "orphans:"; pgrep -fl "$KLI_ROOT/libexec/$mod"; pkill -f "$KLI_ROOT/libexec/$mod"; return 1
    }
}

@test "kli top: Ctrl+C leaves no orphaned refresh loop" {
    kubectl top nodes >/dev/null 2>&1 || skip "metrics-server not ready"
    refresh_loop_dies_on_interrupt kli-top
}

@test "kli nodes: Ctrl+C leaves no orphaned refresh loop" {
    kubectl top nodes >/dev/null 2>&1 || skip "metrics-server not ready"
    refresh_loop_dies_on_interrupt kli-node
}

@test "kli top: the loop also dies on a normal exit" {
    kubectl top nodes >/dev/null 2>&1 || skip "metrics-server not ready"
    use_fzf_fake
    run "$KLI_ROOT/libexec/kli-top" </dev/null
    wait_for 5 no_procs kli-top
}

# --- Startup defects ---
@test "unreachable cluster: clear message, non-zero exit, no hang when not a TTY" {
    local cfg="$BATS_TEST_TMPDIR/dead.kubeconfig"
    kubectl config view --raw | sed -E 's#server: https://[^ ]+#server: https://127.0.0.1:1#' > "$cfg"
    KUBECONFIG="$cfg" run "$KLI" </dev/null
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cluster unreachable"* ]] || false
}

@test "old fzf: startup refuses with an upgrade hint" {
    use_fzf_fake
    FZF_FAKE_VERSION=0.44.1 run "$KLI" </dev/null
    [ "$status" -eq 1 ]
    [[ "$output" == *"too old"* && "$output" == *"0.59.0"* ]]
}

@test "home menu: no GKE entry on a non-GKE setup, GKE entry with stubbed gcloud" {
    use_fzf_fake
    KLI_GKE=off run "$KLI" </dev/null
    ! grep -q 'GKE' "$FZF_FAKE_DIR/call-1.stdin" || false
    grep -q 'CLUSTER HEALTH' "$FZF_FAKE_DIR/call-1.stdin"
    rm -f "$FZF_FAKE_DIR"/call-*
    use_gcloud_stub
    KLI_TEST_CONTEXT=gke_proj_europe-west4_cl run "$KLI" </dev/null
    grep -q $'^GKE\t' "$FZF_FAKE_DIR/call-1.stdin"
    grep -Eq -- '--header(-label)?=.*GKE' "$FZF_FAKE_DIR/call-1.args"
}

@test "home menu: entries sit under section titles the cursor skips" {
    require_kind
    use_fzf_fake
    KLI_GKE=off run "$KLI" </dev/null
    stdin="$FZF_FAKE_DIR/call-1.stdin"
    # A title row has an empty label column and a type; entries start with their label.
    grep -q $'^\t.*EXPLORE.*\tfirst$' "$stdin"
    grep -q $'^\t.*DIAGNOSE.*\ttitle$' "$stdin"
    grep -q $'^\t\tspacer$' "$stdin"
    grep -q $'^DOCTOR\t.*Doctor .*why is this workload failing.*\tentry$' "$stdin"
    # Search is the first real entry, right under the first title.
    [ "$(sed -n 2p "$stdin" | cut -f1)" = "SEARCH" ]
    # The movement keys step over titles and spacers.
    grep -q -- 'down:down+transform' "$FZF_FAKE_DIR/call-1.args"
    grep -q -- 'up:up+transform' "$FZF_FAKE_DIR/call-1.args"
}

@test "home menu: the health line counts what is broken on the cluster" {
    require_kind
    run "$KLI" --health-summary
    [ "$status" -eq 0 ]
    [[ "$output" =~ ✖\ [0-9]+\ pods ]] || false
    [[ "$output" =~ ✖\ [0-9]+\ jobs ]] || false
}

@test "search: one list of pods and workloads across namespaces, in one kubectl call" {
    require_kind
    run "$KLI" search --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'KIND\tNAMESPACE\tNAME\tINFO' ]
    grep -q $'^deployments\toom\thog\t' <<< "$output"
    grep -q $'^pods\tcrashloop\tcrasher-' <<< "$output"
    grep -q $'^cronjobs\tfailed-job\tnightly\t' <<< "$output"
    grep -q $'^rollouts\trollouts\tcanary-demo' <<< "$output"
    # A query filters on any column.
    run "$KLI" search --plain chatty
    [ "$(grep -c . <<< "$output")" -eq 5 ]   # header + deployment + 3 pods
}

@test "search: enter opens the object's action menu, which chains actions on the same object" {
    require_kind
    use_fzf_fake
    # search list -> pick the deployment -> action menu -> describe -> action menu again -> esc
    fzf_answer 'chatty\n\n· deployments  logs  chatty  3/3 3 3 1h'
    fzf_answer "describe        Full details"
    fzf_answer ""
    fzf_answer ""
    run bash -c "printf ' ' | '$KLI' search --tui"
    # call 1: search, call 2: action menu, call 3: action menu again (same object)
    grep -q 'deployments · chatty · ns: logs' "$FZF_FAKE_DIR/call-2.args"
    grep -q 'deployments · chatty · ns: logs' "$FZF_FAKE_DIR/call-3.args"
    grep -q $'\tkubectl describe deployments chatty -n logs' "$KLI_STATE_DIR/audit.log"
}

@test "search: a direct key runs the action and comes back to the list with the query kept" {
    require_kind
    use_fzf_fake
    fzf_answer 'hog\nctrl-y\n· deployments  oom  hog  0/1 1 0 1h'
    fzf_answer ""
    run bash -c "'$KLI' search --tui < /dev/null"
    grep -q $'\tkubectl get deployments hog -n oom -o yaml' "$KLI_STATE_DIR/audit.log"
    # Second call is the list again, with the query restored.
    grep -q -- '--query' "$FZF_FAKE_DIR/call-2.args"
    grep -qx 'hog' "$FZF_FAKE_DIR/call-2.args"
}

@test "search: favorites come first, then recently opened objects" {
    require_kind
    use_fzf_fake
    run "$KLI" search --favorite deployment oom hog
    [ "$output" = "added" ]
    # Opening an object's action menu makes it a recent one.
    fzf_answer '\n\n· deployments  logs  chatty  3/3 3 3 1h'
    fzf_answer ""
    fzf_answer ""
    run bash -c "'$KLI' search --tui < /dev/null"
    # The mark is not searched: ^pods still means "pods only".
    grep -qx -- '--nth' "$FZF_FAKE_DIR/call-1.args"
    run "$KLI" search --list
    [[ "$(printf '%s\n' "$output" | sed -n 1p | strip_ansi)" == "★ deployments"*" oom "*" hog "* ]] || false
    [[ "$(printf '%s\n' "$output" | sed -n 2p | strip_ansi)" == "↺ deployments"*" logs "*" chatty "* ]] || false
    run "$KLI" search --favorites
    [[ "$output" == *"deployments${T}oom${T}hog"* ]] || false
    run "$KLI" search --favorite deployments oom hog
    [ "$output" = "removed" ]
    run "$KLI" search --favorites
    [[ "$output" != *"hog"* ]] || false
}

@test "search: favorites and recents are per context" {
    require_kind
    printf 'other-context\tdeployments\toom\thog\n' > "$KLI_CONFIG_DIR/favorites"
    run "$KLI" search --list
    ! printf '%s\n' "$output" | strip_ansi | grep -q '^★' || false
}

@test "search: several rows selected run one read-only action on all of them" {
    require_kind
    use_fzf_fake
    fzf_answer '\n\n· deployments  logs  chatty  3/3 3 3 1h\n· deployments  oom  hog  0/1 1 0 1h'
    fzf_answer "describe${T}Describe the 2 objects"
    fzf_answer ""
    run bash -c "'$KLI' search --tui < /dev/null"
    # call 2 is the batch menu: both objects in its header.
    grep -q '2 OBJECTS SELECTED' "$FZF_FAKE_DIR/call-2.args"
    grep -q $'^describe\t' "$FZF_FAKE_DIR/call-2.stdin"
    grep -q $'^restart\t' "$FZF_FAKE_DIR/call-2.stdin"
    ! grep -q $'^delete\t' "$FZF_FAKE_DIR/call-2.stdin" || false
    [[ "$output" == *"kubectl describe deployments chatty -n logs"* ]] || false
    [[ "$output" == *"kubectl describe deployments hog -n oom"* ]] || false
    grep -q $'\tkubectl describe deployments hog -n oom' "$KLI_STATE_DIR/audit.log"
}

@test "search: a batch mutation asks once and does nothing when declined" {
    require_kind
    use_fzf_fake
    local before
    before=$(kubectl -n logs get deployment chatty -o jsonpath='{.metadata.generation}')
    fzf_answer '\n\n· deployments  logs  chatty  3/3 3 3 1h\n· deployments  hpa  web  1/1 1 1 1h'
    fzf_answer "restart${T}Rollout restart the 2 workloads"
    fzf_answer ""
    run bash -c "printf 'n\n' | '$KLI' search --tui"
    [[ "$output" == *"Restart these 2 objects? (y/N)"* ]] || false
    [[ "$output" == *"Cancelled"* ]] || false
    [ "$(kubectl -n logs get deployment chatty -o jsonpath='{.metadata.generation}')" = "$before" ]
    ! grep -q 'rollout restart' "$KLI_STATE_DIR/audit.log" 2>/dev/null || false
}

@test "search: a batch delete of pods runs after one confirmation" {
    require_kind
    use_fzf_fake
    kubectl -n "$NS" run batch-a --image=registry.k8s.io/pause:3.9 --restart=Never >/dev/null
    kubectl -n "$NS" run batch-b --image=registry.k8s.io/pause:3.9 --restart=Never >/dev/null
    fzf_answer "\\n\\n· pods  $NS  batch-a  1/1 Running 0 1s\\n· pods  $NS  batch-b  1/1 Running 0 1s"
    fzf_answer "delete${T}Delete the 2 pods"
    fzf_answer ""
    run bash -c "printf 'y\n' | '$KLI' search --tui"
    [[ "$output" == *"Delete these 2 objects? (y/N)"* ]] || false
    grep -q $'\t0\tkubectl delete pod batch-a -n '"$NS" "$KLI_STATE_DIR/audit.log"
    grep -q $'\t0\tkubectl delete pod batch-b -n '"$NS" "$KLI_STATE_DIR/audit.log"
    wait_for 30 bash -c "! kubectl -n '$NS' get pod batch-a batch-b 2>/dev/null | grep -q batch-"
}

@test "search: read-only offers no batch mutation; on prod a batch needs the count typed" {
    require_kind
    use_fzf_fake
    fzf_answer '\n\n· deployments  logs  chatty  3/3 3 3 1h\n· deployments  hpa  web  1/1 1 1 1h'
    fzf_answer ""
    fzf_answer ""
    KLI_READONLY=1 run bash -c "'$KLI' search --tui < /dev/null"
    ! grep -q $'^restart\t' "$FZF_FAKE_DIR/call-2.stdin" || false
    grep -q $'^describe\t' "$FZF_FAKE_DIR/call-2.stdin"

    rm -f "$FZF_FAKE_DIR"/call-*
    write_config 'prod_patterns=kind-*'
    local before
    before=$(kubectl -n logs get deployment chatty -o jsonpath='{.metadata.generation}')
    fzf_answer '\n\n· deployments  logs  chatty  3/3 3 3 1h\n· deployments  hpa  web  1/1 1 1 1h'
    fzf_answer "restart${T}Rollout restart the 2 workloads"
    fzf_answer ""
    # "y" is not enough on prod: the number of objects must be typed.
    run bash -c "printf 'y\n' | '$KLI' search --tui"
    [[ "$output" == *"Type the number of objects (2) to confirm"* ]] || false
    [[ "$output" == *"Cancelled"* ]] || false
    [ "$(kubectl -n logs get deployment chatty -o jsonpath='{.metadata.generation}')" = "$before" ]
}

@test "search: read-only does not offer the shell key and refuses exec" {
    require_kind
    use_fzf_fake
    fzf_answer ""
    KLI_READONLY=1 run bash -c "'$KLI' search --tui < /dev/null"
    ! grep -q 'ctrl-s' "$FZF_FAKE_DIR/call-1.args" || false
    grep -q 'ctrl-l,ctrl-d,ctrl-x,ctrl-y' "$FZF_FAKE_DIR/call-1.args"
}
