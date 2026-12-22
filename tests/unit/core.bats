#!/usr/bin/env bats
# Pure-function tests for kli-lib / kli-ui. No cluster needed.

load ../lib/helpers

setup() {
    setup_kli_env
    export KLI_TEST_CONTEXT="dev-cluster"
    load_kli_lib
}

@test "version_ge compares dotted versions numerically" {
    version_ge 0.62.0 0.59.0
    version_ge 0.59.0 0.59.0
    version_ge 1.0 0.99.9
    ! version_ge 0.58.9 0.59.0 || false
    ! version_ge 0.9.0 0.59.0 || false
}

@test "fzf check rejects versions older than the minimum" {
    use_fzf_fake
    FZF_FAKE_VERSION=0.40.0 run kli_check_fzf
    [ "$status" -ne 0 ]
    [[ "$output" == *"too old"* ]] || false
    [[ "$output" == *"$KLI_MIN_FZF"* ]] || false
    FZF_FAKE_VERSION=0.62.0 run kli_check_fzf
    [ "$status" -eq 0 ]
}

@test "config: known keys are loaded, quotes stripped, unknown keys ignored" {
    write_config '# comment' 'prod_patterns = "*prod*,live-*"' "shell='zsh'" \
        'refresh_interval=30  ' 'not_a_key=1' 'garbage line'
    kli_load_config
    [ "$KLI_CFG_prod_patterns" = "*prod*,live-*" ]
    [ "$KLI_CFG_shell" = "zsh" ]
    [ "$KLI_CFG_refresh_interval" = "30" ]
    [ -z "${KLI_CFG_not_a_key:-}" ]
}

@test "config: values are data, never executed" {
    write_config "shell=\$(touch $BATS_TEST_TMPDIR/pwned)" "theme=\`touch $BATS_TEST_TMPDIR/pwned2\`" \
        "touch $BATS_TEST_TMPDIR/pwned3"
    kli_load_config
    [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
    [ ! -e "$BATS_TEST_TMPDIR/pwned2" ]
    [ ! -e "$BATS_TEST_TMPDIR/pwned3" ]
    [[ "$KLI_CFG_shell" == '$(touch'* ]] || false
}

@test "prod pattern matching: globs, lists, case-insensitive" {
    kli_match_patterns "gke_acme_europe-west4_prod-ew4" "*prod*"
    kli_match_patterns "PROD-EU" "*prod*"
    kli_match_patterns "live-eu" "*prod*, live-*"
    ! kli_match_patterns "staging" "*prod*,live-*" || false
    ! kli_match_patterns "staging" "" || false
    ! kli_match_patterns "" "*" || false
}

@test "prod pattern matching is immune to files in the working directory" {
    mkdir -p "$BATS_TEST_TMPDIR/cwd" && cd "$BATS_TEST_TMPDIR/cwd"
    touch my-prod-notes kli-audit
    kli_match_patterns "gke_acme_europe-west4_prod-ew4" "*prod*"
    kli_match_patterns "audit-eu" "*audit*,other"
    ! kli_match_patterns "staging" "*prod*" || false
    # globbing is restored for the caller
    [ "$(echo my-*)" = "my-prod-notes" ]
}

@test "context name: fast kubeconfig parse follows kubectl merge rules" {
    unset KLI_TEST_CONTEXT
    local a="$BATS_TEST_TMPDIR/a.yaml" b="$BATS_TEST_TMPDIR/b.yaml" c="$BATS_TEST_TMPDIR/c.yaml"
    printf '%s\n' 'apiVersion: v1' 'kind: Config' 'current-context: ""' > "$a"
    printf '%s\n' 'apiVersion: v1' 'kind: Config' 'current-context: "gke_p_europe-west4_prod"  ' > "$b"
    printf '%s\n' 'apiVersion: v1' 'kind: Config' 'current-context: staging' > "$c"
    [ "$(KUBECONFIG="$c" kli_kubeconfig_context)" = "staging" ]
    [ "$(KUBECONFIG="$a:$b:$c" kli_kubeconfig_context)" = "gke_p_europe-west4_prod" ]
    [ "$(KUBECONFIG="$BATS_TEST_TMPDIR/missing:$c" kli_kubeconfig_context)" = "staging" ]
    ! KUBECONFIG="$a" kli_kubeconfig_context || false
    if command -v kubectl >/dev/null; then
        [ "$(KUBECONFIG="$a:$b:$c" kubectl config current-context)" = "gke_p_europe-west4_prod" ]
        [ "$(KUBECONFIG="$c:$b" kubectl config current-context)" = "staging" ]
    fi
    KLI_CTX_CACHE=""
    [ "$(KUBECONFIG="$a:$b:$c" kli_context)" = "gke_p_europe-west4_prod" ]
}

@test "F01: default pattern flags *prod* contexts only" {
    KLI_TEST_CONTEXT="prod-ew4" kli_is_prod
    ! KLI_TEST_CONTEXT="kind-kli-test" kli_is_prod || false
}

@test "F01: prod tag is injected into every fzf border label" {
    use_fzf_fake
    KLI_CFG_prod_patterns="dev-*"
    unset KLI_PROD_TAG
    echo row | fzf --border-label=" esc: return " --header-label=x || true
    grep -q -- '--border-label= ▲ PROD · dev-cluster • esc: return ' "$FZF_FAKE_DIR/call-1.args"
    grep -q -- '--color=border:1,label:1:bold' "$FZF_FAKE_DIR/call-1.args"
}

@test "F01: non-prod contexts get an untouched fzf" {
    use_fzf_fake
    unset KLI_PROD_TAG
    echo row | fzf --border-label=" esc: return " || true
    grep -qx -- '--border-label= esc: return ' "$FZF_FAKE_DIR/call-1.args"
    ! grep -q 'PROD' "$FZF_FAKE_DIR/call-1.args" || false
}

@test "F01: status bar shows the red banner on prod only" {
    run draw_status_bar "test"
    [[ "$output" != *"PROD"* ]] || false
    KLI_CFG_prod_patterns="dev-*"
    run draw_status_bar "test"
    [[ "$output" == *"PROD · dev-cluster"* ]] || false
}

@test "F02: mutating verb classification" {
    local v
    for v in edit delete scale exec port-forward cordon uncordon drain debug trigger suspend resume \
             restart apply cp "rollout restart" "rollout undo"; do
        kli_is_mutating "$v" || { echo "expected mutating: $v"; return 1; }
    done
    for v in get describe logs top explain events doctor "rollout status" "rollout history"; do
        ! kli_is_mutating "$v" || { echo "expected read-only: $v"; return 1; }
    done
}

@test "F02: guard refuses mutations in read-only mode" {
    KLI_READONLY=1 run kli_guard_mutation delete
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused"* && "$output" == *"read-only"* ]]
    KLI_READONLY=1 run kli_guard_mutation get
    [ "$status" -eq 0 ]
    run kli_guard_mutation delete
    [ "$status" -eq 0 ]
}

@test "F02: readonly_contexts config makes a context read-only" {
    KLI_CFG_readonly_contexts="dev-*"
    kli_is_readonly
    run kli_guard_mutation scale
    [ "$status" -eq 3 ]
    KLI_CFG_readonly_contexts="other"
    ! kli_is_readonly || false
}

@test "F03: non-prod confirmation is y/N" {
    run kli_confirm "deployments/web" <<< "y"
    [ "$status" -eq 0 ]
    run kli_confirm "deployments/web" <<< "n"
    [ "$status" -eq 1 ]
    run kli_confirm "deployments/web" <<< ""
    [ "$status" -eq 1 ]
}

@test "F03: prod confirmation requires typing the resource name" {
    KLI_CFG_prod_patterns="dev-*"
    run kli_confirm "deployments/web" <<< "y"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cancelled"* ]] || false
    run kli_confirm "deployments/web" <<< "wbe"
    [ "$status" -eq 1 ]
    run kli_confirm "deployments/web" <<< "web"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Type the resource name (web)"* ]] || false
}

@test "F05: audit line is TSV with timestamp, context, namespace, rc, command" {
    kli_audit 0 "kubectl get pods -n shop"
    kli_audit 1 "kubectl delete pod x --namespace=billing"
    kli_audit 0 "kubectl get nodes"
    local file; file=$(kli_audit_file)
    [ "$(wc -l < "$file" | tr -d ' ')" -eq 3 ]
    awk -F'\t' 'NR==1{ok = ($1 ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$/ && $2=="dev-cluster" && $3=="shop" && $4=="0" && $5=="kubectl get pods -n shop")} END{exit !ok}' "$file"
    awk -F'\t' 'NR==2{ok = ($3=="billing" && $4=="1")} NR==3{ok = ok && ($3=="-")} END{exit !ok}' "$file"
}

@test "F05: secrets never reach the audit log" {
    kli_audit 0 "kubectl create secret generic db --from-literal=password=hunter2 --from-literal user=admin -n shop"
    kli_audit 0 "kubectl create secret docker-registry r --docker-password=s3cr3t --docker-username=bob"
    kli_audit 0 "curl https://x/y?token=abcdef&x=1"
    local file; file=$(kli_audit_file)
    ! grep -q 'hunter2' "$file" || false
    ! grep -q 's3cr3t' "$file" || false
    ! grep -q 'abcdef' "$file" || false
    grep -q -- '--from-literal=password=\*\*\*' "$file"
}

@test "F05: secret values with spaces or quotes are masked whole" {
    kli_audit 0 "$(kli_cmdline kubectl create secret generic s --from-literal='pw=correct horse' \
        --from-literal="k=it's" --token 'tok en' '--password=p q' DB_PASSWORD='hun ter' -n 'my ns')"
    local file; file=$(kli_audit_file)
    ! grep -qE "horse|correct|it'|tok en|p q|hun" <(cut -f5 "$file") || false
    grep -qF -- "--from-literal=pw=*** --from-literal=k=*** --token *** --password=*** DB_PASSWORD=*** -n 'my ns'" "$file"
}

@test "F05: the state folder is private, and an older open one is closed" {
    KLI_STATE_DIR="$BATS_TEST_TMPDIR/new/kli"
    kli_audit 0 "kubectl get ns"
    [ "$(ls -ld "$KLI_STATE_DIR" | cut -c1-10)" = "drwx------" ]
    KLI_STATE_DIR="$BATS_TEST_TMPDIR/old"
    mkdir -m 755 "$KLI_STATE_DIR"
    kli_state_dir >/dev/null
    [ "$(ls -ld "$KLI_STATE_DIR" | cut -c1-10)" = "drwx------" ]
}

@test "F05: audit_log config overrides the path" {
    KLI_CFG_audit_log="$BATS_TEST_TMPDIR/custom/audit.tsv"
    kli_audit 0 "kubectl get ns"
    [ -s "$BATS_TEST_TMPDIR/custom/audit.tsv" ]
}

@test "kli_cmdline quotes only what needs quoting" {
    [ "$(kli_cmdline kubectl get pods -n shop)" = "kubectl get pods -n shop" ]
    [ "$(kli_cmdline kubectl patch x -p '{"a":1}')" = "kubectl patch x -p '{\"a\":1}'" ]
    [ "$(kli_cmdline sh -c "echo it's")" = "sh -c 'echo it'\\''s'" ]
}

@test "F06: session timer math" {
    kli_session_expired 1000 1060 1
    ! kli_session_expired 1000 1059 1 || false
    ! kli_session_expired 1000 9999 0 || false
    ! kli_session_expired "" 9999 5 || false
}

@test "F06: timer starts on prod, fires after the delay, clears off prod" {
    KLI_CFG_prod_patterns="dev-*"
    KLI_CFG_prod_session_minutes=1
    KLI_NOW=1000 run kli_prod_session_due
    [ "$status" -ne 0 ]
    [ -s "$KLI_STATE_DIR/prod-session" ]
    KLI_NOW=1030 run kli_prod_session_due
    [ "$status" -ne 0 ]
    KLI_NOW=1061 run kli_prod_session_due
    [ "$status" -eq 0 ]
    KLI_CFG_prod_patterns="nothing"
    KLI_NOW=2000 run kli_prod_session_due
    [ "$status" -ne 0 ]
    [ ! -e "$KLI_STATE_DIR/prod-session" ]
}

@test "F30: GKE context name parsing and config overrides" {
    kli_gke_parse_context "gke_my-proj_europe-west4_cluster_with_underscores"
    [ "$KLI_GKE_PROJECT" = "my-proj" ]
    [ "$KLI_GKE_LOCATION" = "europe-west4" ]
    [ "$KLI_GKE_CLUSTER" = "cluster_with_underscores" ]
    ! kli_gke_parse_context "kind-kli-test" || false
    KLI_CFG_gke_project=p; KLI_CFG_gke_location=europe-west1-b; KLI_CFG_gke_cluster=c
    kli_gke_parse_context "kind-kli-test"
    [ "$KLI_GKE_PROJECT/$KLI_GKE_LOCATION/$KLI_GKE_CLUSTER" = "p/europe-west1-b/c" ]
}

@test "F48: custom action files are parsed and matched by resource" {
    mkdir -p "$KLI_CONFIG_DIR/actions.d"
    printf '%s\n' 'name=image' 'description=Show container images' 'resource=pods' \
        "command=kubectl get pod {name} -n {ns} -o jsonpath='{.spec.containers[*].image}'" \
        'mutating=false' > "$KLI_CONFIG_DIR/actions.d/image.action"
    printf '%s\n' 'name=bounce' 'resource=deployment' 'command=kubectl rollout restart deployment/{name} -n {ns}' \
        'mutating=true' > "$KLI_CONFIG_DIR/actions.d/bounce.action"
    [ "$(kli_actions_for pods | wc -l | tr -d ' ')" -eq 1 ]
    [ "$(kli_actions_for deployments | wc -l | tr -d ' ')" -eq 1 ]
    [ -z "$(kli_actions_for services)" ]
    local f; f=$(kli_actions_for pods)
    [ "$(kli_action_field "$f" name)" = "image" ]
    [ "$(kli_action_field "$f" mutating)" = "false" ]
    [[ "$(kli_action_field "$f" command)" == *"{name}"* ]] || false
}

@test "F49: cache returns the stored value within the TTL and refreshes after" {
    local counter="$BATS_TEST_TMPDIR/n"
    echo 0 > "$counter"
    bump() { local n; n=$(cat "$counter"); echo $((n + 1)) > "$counter"; echo "value-$((n + 1))"; }
    [ "$(kli_cache k 60 bump)" = "value-1" ]
    [ "$(kli_cache k 60 bump)" = "value-1" ]
    [ "$(kli_cache k 0 bump)" = "value-2" ]
    [ "$(KLI_NO_CACHE=1 kli_cache k 60 bump)" = "value-3" ]
}

@test "F49: failed commands are not cached" {
    fail() { echo partial; return 1; }
    run kli_cache bad 60 fail
    [ "$status" -ne 0 ]
    [ -z "$(ls "$KLI_STATE_DIR/cache" 2>/dev/null)" ]
}

@test "learn mode: env beats state file beats config" {
    ! kli_learn_on || false
    KLI_CFG_learn=on
    kli_learn_on
    [ "$(kli_learn_toggle)" = "off" ]
    ! kli_learn_on || false
    KLI_LEARN=1 kli_learn_on
}

@test "command table: every command maps to a module, no duplicate names" {
    run "$KLI" --commands
    [ "$status" -eq 0 ]
    [ "$(printf '%s\n' "$output" | cut -d: -f1 | sort | uniq -d | wc -l | tr -d ' ')" -eq 0 ]
    [[ "$output" == *"health:"* && "$output" == *"doctor:"* && "$output" == *"lab:"* ]]
}

@test "help: --help, -h and --info print one page, plain when piped, every command in a section" {
    run "$KLI" --help
    [ "$status" -eq 0 ]
    [[ "$output" != *$'\033'* ]] || false
    for s in USAGE "START HERE" COMMANDS OPTIONS KEYS SAFETY FILES REQUIREMENTS EXPLORE DIAGNOSE PLATFORM LEARN SESSION; do
        [[ "$output" == *"$s"* ]] || { echo "missing: $s"; false; }
    done
    for c in $("$KLI" --commands | cut -d: -f1); do
        printf '%s\n' "$output" | grep -qE "^      $c +" || { echo "not listed: $c"; false; }
    done
    [ "$(KLI_LANG=en "$KLI" -h)" = "$output" ]
    [ "$(KLI_LANG=en "$KLI" --info)" = "$output" ]
}

@test "help: wrapped to the width, from 40 to 200 columns, nothing lost" {
    local w words
    # Short file paths: the test folders are longer than a narrow line.
    export HOME="$BATS_TEST_TMPDIR" KLI_CONFIG_DIR="$BATS_TEST_TMPDIR/c" KLI_STATE_DIR="$BATS_TEST_TMPDIR/s"
    words=$(COLUMNS=200 "$KLI" --help </dev/null | tr -s ' \n' '\n\n' | sort | tr '\n' ' ')
    for w in 40 46 64 80 120 200; do
        run env COLUMNS=$w "$KLI" --help </dev/null
        [ "$status" -eq 0 ]
        [ "$(printf '%s\n' "$output" | awk -v w=$w 'length($0) > w' | wc -l | tr -d ' ')" -eq 0 ] || { echo "too long at $w"; false; }
        # Below 50 columns the title is split and overlong words are cut.
        [ "$w" -lt 50 ] || [ "$(printf '%s\n' "$output" | tr -s ' \n' '\n\n' | sort | tr '\n' ' ')" = "$words" ] || { echo "words differ at $w"; false; }
    done
}

@test "help: in the frame each entry is one item, its wrapped lines together" {
    run bash -c "'$KLI' --help-rows 60 | tr '\\0' '@'"
    [[ "$output" == *"@      "*"logs"*"--workload"*"@"* ]] || false
    [ "$("$KLI" --help-rows 60 | tr -cd '\\000' | wc -c | tr -d ' ')" -gt 80 ]
}

@test "help: the home menu ends with Help, which opens the same page" {
    run bash -c "sed -n '/^kli_home_entries() {/,/^EOF$/p' '$KLI_ROOT/libexec/kli' | grep '|' | tail -1"
    [[ "$output" == "HELP|kli --info|"*"|SESSION|"*"|help" ]] || false
}

@test "unknown command exits 2 without touching the cluster" {
    KUBECONFIG=/nonexistent run "$KLI" definitely-not-a-command
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown command"* ]] || false
}

@test "kli_verb_fits: actions offered depend on the kind" {
    kli_verb_fits exec pods
    kli_verb_fits exec pod
    ! kli_verb_fits exec services || false
    ! kli_verb_fits exec deployments.apps || false
    kli_verb_fits logs rollouts.argoproj.io
    ! kli_verb_fits logs services || false
    kli_verb_fits scale deployments
    ! kli_verb_fits scale pods || false
    ! kli_verb_fits rollout jobs || false
    kli_verb_fits port-forward svc
    ! kli_verb_fits doctor configmaps || false
    # Generic verbs fit everything, including unknown CRDs.
    kli_verb_fits describe certificates.cert-manager.io
    kli_verb_fits delete widgets.example.com
}

@test "kli_feed: a complete answer is reused within the TTL, dropped after a change" {
    n="$BATS_TEST_TMPDIR/calls"
    produce() { echo x >> "$n"; printf 'row-a\nrow-b\n'; }
    [ "$(kli_feed demo 60 produce)" = $'row-a\nrow-b' ]
    [ "$(kli_feed demo 60 produce)" = $'row-a\nrow-b' ]
    [ "$(grep -c x "$n")" -eq 1 ]
    ! kli_feed_empty demo || false
    kli_feed_drop
    kli_feed demo 60 produce >/dev/null
    [ "$(grep -c x "$n")" -eq 2 ]
    # TTL 0: always asked again.
    kli_feed demo 0 produce >/dev/null
    [ "$(grep -c x "$n")" -eq 3 ]
}

@test "kli_feed: a failed or empty answer is never served from the cache" {
    n="$BATS_TEST_TMPDIR/calls"
    broken() { echo x >> "$n"; printf 'partial\n'; return 1; }
    kli_feed bad 60 broken >/dev/null
    kli_feed bad 60 broken >/dev/null
    [ "$(grep -c x "$n")" -eq 2 ]
    nothing() { echo x >> "$n"; }
    kli_feed none 60 nothing >/dev/null
    kli_feed_empty none
    kli_feed none 60 nothing >/dev/null
    [ "$(grep -c x "$n")" -eq 4 ]
}

@test "kli_feed: an empty list counts only when produced since the screen opened; a failure is noted" {
    nothing() { :; }
    since=$(date +%s)
    kli_feed none 60 nothing >/dev/null
    kli_feed_empty none "$since"
    # Left before the list arrived: an older empty answer says nothing now.
    ! kli_feed_empty none $((since + 3600)) || false
    ! kli_feed_failed none "$since" || false
    unreadable() { return 1; }
    kli_feed down 60 unreadable >/dev/null
    kli_feed_failed down "$since"
    ! kli_feed_empty down "$since" || false
    # The next good answer clears the failure.
    kli_feed down 60 nothing >/dev/null
    ! kli_feed_failed down "$since" || false
}

@test "keys help: lists the direct keys" {
    run kli_keys_help
    [[ "$output" == *"ctrl+l"*"logs"* ]] || false
    [[ "$output" == *"ctrl+x"*"doctor"* ]] || false
}
