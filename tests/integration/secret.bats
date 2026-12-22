#!/usr/bin/env bats
# kli-secret: masked listing, explicit reveal/copy, audit, prod confirmation.

load ../lib/helpers

NS=t-secret
MARKER='s3cr3t-MARKER-9431'
# The base64 form is as good as the value: it must not leak either.
MARKER_B64='czNjcjN0LU1BUktFUi05NDMx'

setup_file() {
    command -v kubectl >/dev/null || return 0
    assert_kind_context 2>/dev/null || return 0
    kubectl get ns default --request-timeout=5s >/dev/null 2>&1 || return 0
    local d="$BATS_FILE_TMPDIR"
    kubectl delete ns "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
    kubectl create ns "$NS" >/dev/null
    printf 'admin' > "$d/username"
    printf '%s' "$MARKER" > "$d/password"
    printf '{"db":"main","port":5432}' > "$d/config.json"
    : > "$d/empty"
    printf 'line one\nline two\n' > "$d/notes"
    printf 'ab\000\001\002cd' > "$d/blob.bin"
    local files=(--from-file="$d/username" --from-file="$d/password" --from-file="$d/config.json"
        --from-file="$d/empty" --from-file="$d/notes" --from-file="$d/blob.bin")
    if command -v openssl >/dev/null; then
        openssl req -x509 -newkey rsa:2048 -nodes -keyout "$d/tls.key" -out "$d/tls.crt" \
            -days 30 -subj "/CN=kli-secret-test" >/dev/null 2>&1
        files+=(--from-file="$d/tls.crt" --from-file="$d/tls.key")
    fi
    kubectl create secret generic creds -n "$NS" "${files[@]}" >/dev/null
    kubectl create secret generic hollow -n "$NS" >/dev/null
    # The pod only has to exist: the preview reads its spec.
    kubectl apply -n "$NS" -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
spec:
  replicas: 1
  selector:
    matchLabels: {app: app}
  template:
    metadata:
      labels: {app: app}
    spec:
      containers:
        - name: main
          image: registry.k8s.io/pause:3.9
          envFrom:
            - secretRef: {name: creds}
          volumeMounts:
            - {name: creds, mountPath: /creds}
      volumes:
        - name: creds
          secret: {secretName: creds}
YAML
}

teardown_file() {
    command -v kubectl >/dev/null || return 0
    assert_kind_context 2>/dev/null || return 0
    kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
}

setup() {
    setup_kli_env
    SECRET="$KLI_ROOT/libexec/kli-secret"
    AUDIT="$KLI_STATE_DIR/audit.log"
}

# row KEY: the listing row of KEY, from $output.
row() { printf '%s\n' "$output" | awk -F'\t' -v k="$1" '$1 == k'; }

no_leak() {
    ! grep -q -- "$MARKER" <<< "$1" || return 1
    ! grep -q -- "$MARKER_B64" <<< "$1" || return 1
}

# Run a command on a pseudo-terminal (stdout must be a TTY for the screens).
# The newlines answer "press any key" and leave a confirmation empty: script
# does not turn the end of its own stdin into an end of file on the terminal.
tty_run() {
    if [[ "$(uname)" == "Darwin" ]]; then
        printf '\n\n\n\n\n\n' | script -q /dev/null "$@"
    else
        printf '\n\n\n\n\n\n' | script -qec "$(printf '%q ' "$@")" /dev/null
    fi
}

# A clipboard that is a file: the developer's own clipboard is left alone.
use_fake_pbcopy() {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    export CLIP_FILE="$BATS_TEST_TMPDIR/clipboard"
    printf '#!/usr/bin/env bash\ncat > "$CLIP_FILE"\n' > "$BATS_TEST_TMPDIR/bin/pbcopy"
    chmod +x "$BATS_TEST_TMPDIR/bin/pbcopy"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "secret: the listing shows every key with its size and kind, never a value" {
    require_kind
    run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# secret $NS/creds on kind-kli-test, type Opaque" ]
    [ "${lines[1]}" = $'KEY\tBYTES\tKIND\tVALUE' ]
    [ "$(row username)" = $'username\t5\ttext\t••••••••' ]
    [ "$(row password)" = $'password\t18\ttext\t••••••••' ]
    [ "$(row config.json)" = $'config.json\t25\tjson\t••••••••' ]
    [ "$(row empty)" = $'empty\t0\tempty\t••••••••' ]
    [ "$(row notes)" = $'notes\t18\tmultiline\t••••••••' ]
    [ "$(row blob.bin)" = $'blob.bin\t7\tbinary\t••••••••' ]
    no_leak "$output"
    ! grep -q 'admin' <<< "$output" || false
    ! grep -q 'line one' <<< "$output" || false
    ! grep -q 'BEGIN' <<< "$output" || false
    # Every row carries the mask and nothing else in the VALUE column.
    [ "$(printf '%s\n' "$output" | sed '1,2d' | awk -F'\t' '$4 != "••••••••"' | wc -l | tr -d ' ')" -eq 0 ]
    # A listing is not a reveal.
    [ ! -s "$AUDIT" ]
}

@test "secret: certificate and private key are recognised without being shown" {
    require_kind
    command -v openssl >/dev/null || skip "openssl not installed"
    run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 0 ]
    local crt_bytes key_bytes
    crt_bytes=$(wc -c < "$BATS_FILE_TMPDIR/tls.crt" | tr -d ' ')
    key_bytes=$(wc -c < "$BATS_FILE_TMPDIR/tls.key" | tr -d ' ')
    [ "$(row tls.crt)" = "tls.crt"$'\t'"$crt_bytes"$'\tcertificate\t••••••••' ]
    [ "$(row tls.key)" = "tls.key"$'\t'"$key_bytes"$'\tprivate-key\t••••••••' ]
}

@test "secret: listing and reveal work without jq" {
    require_kind
    KLI_NO_JQ=1 run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$(row password)" = $'password\t18\ttext\t••••••••' ]
    [ "$(row notes)" = $'notes\t18\tmultiline\t••••••••' ]
    [ "$(row blob.bin)" = $'blob.bin\t7\tbinary\t••••••••' ]
    # json is only told apart with jq.
    [ "$(row config.json)" = $'config.json\t25\ttext\t••••••••' ]
    no_leak "$output"
    KLI_NO_JQ=1 run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$status" -eq 0 ]
    [ "$output" = "$MARKER" ]
}

@test "secret: --reveal prints exactly the value and audits the key, not the value" {
    require_kind
    run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$status" -eq 0 ]
    [ "$output" = "$MARKER" ]
    grep -q "reveal secret $NS/creds key password" "$AUDIT"
    [ "$(wc -l < "$AUDIT" | tr -d ' ')" -eq 1 ]
    no_leak "$(cat "$AUDIT")"
    # stdout alone is the value, byte for byte (no added newline in a pipe).
    [ "$("$SECRET" creds -n "$NS" --key password --reveal 2>/dev/null | wc -c | tr -d ' ')" -eq 18 ]
    "$SECRET" creds -n "$NS" --key notes --reveal 2>/dev/null > "$BATS_TEST_TMPDIR/notes"
    cmp "$BATS_TEST_TMPDIR/notes" "$BATS_FILE_TMPDIR/notes"
    run "$SECRET" creds -n "$NS" --key empty --reveal
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run "$SECRET" creds -n "$NS" --key=config.json --reveal
    [ "$output" = '{"db":"main","port":5432}' ]
}

@test "secret: base64 fallback decodes when openssl is not used" {
    require_kind
    KLI_NO_OPENSSL=1 run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$status" -eq 0 ]
    [ "$output" = "$MARKER" ]
    KLI_NO_OPENSSL=1 run "$SECRET" creds -n "$NS" --plain
    [ "$(row notes)" = $'notes\t18\tmultiline\t••••••••' ]
    [ "$(row blob.bin)" = $'blob.bin\t7\tbinary\t••••••••' ]
}

@test "secret: a binary value is not dumped" {
    require_kind
    run "$SECRET" creds -n "$NS" --key blob.bin --reveal
    [ "$status" -eq 1 ]
    [ "$output" = "binary value, 7 bytes: not shown (use kubectl get secret ... -o jsonpath to extract it)" ]
    # Nothing was revealed: nothing to audit.
    [ ! -s "$AUDIT" ]
    use_fake_pbcopy
    run "$SECRET" creds -n "$NS" --key blob.bin --copy
    [ "$status" -eq 1 ]
    [ ! -e "$CLIP_FILE" ]
}

@test "secret: unknown key and unknown secret give one line and leak nothing" {
    require_kind
    run "$SECRET" creds -n "$NS" --key nope --reveal
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *'no key "nope" in secret t-secret/creds'* ]] || false
    no_leak "$output"
    ! grep -q 'admin' <<< "$output" || false
    run "$SECRET" creds -n "$NS" --key 'pass word"}}' --reveal
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *'no key'* ]] || false
    for mode in --plain "--key password --reveal" "--key password --copy"; do
        # shellcheck disable=SC2086
        run "$SECRET" ghost -n "$NS" $mode
        [ "$status" -eq 1 ]
        [ "${#lines[@]}" -eq 1 ]
        [ "$output" = "kli-secret: secret $NS/ghost not found on kind-kli-test." ]
    done
    run "$SECRET" creds -n t-secret-nowhere --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [ ! -s "$AUDIT" ]
}

@test "secret: no permission and unreachable cluster give one line" {
    require_kind
    # A kubeconfig for a service account that has no right at all.
    local kc="$BATS_TEST_TMPDIR/kubeconfig-blind"
    kubectl create serviceaccount blind -n "$NS" >/dev/null 2>&1 || true
    cp "$KUBECONFIG" "$kc"
    chmod 600 "$kc"
    KUBECONFIG="$kc" kubectl config set-credentials blind \
        --token="$(kubectl create token blind -n "$NS" --duration=10m)" >/dev/null
    KUBECONFIG="$kc" kubectl config set-context --current --user=blind >/dev/null
    KUBECONFIG="$kc" run kubectl auth can-i get secrets -n "$NS"
    [ "$output" = "no" ] || skip "could not build an unprivileged kubeconfig"
    KUBECONFIG="$kc" run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [ "$output" = "kli-secret: no permission to read secret $NS/creds on kind-kli-test." ]
    KUBECONFIG="$kc" run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    # Unreachable API server.
    sed -E 's#server: https://[^ ]+#server: https://127.0.0.1:1#' "$KUBECONFIG" > "$BATS_TEST_TMPDIR/kubeconfig-down"
    KUBECONFIG="$BATS_TEST_TMPDIR/kubeconfig-down" run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"cannot reach the cluster"* ]] || false
}

@test "secret: on prod a reveal needs the typed secret name" {
    require_kind
    write_config 'prod_patterns=kind-kli-*'
    run "$SECRET" creds -n "$NS" --key password --reveal <<< "y"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cancelled"* ]] || false
    no_leak "$output"
    run "$SECRET" creds -n "$NS" --key password --reveal <<< "cred"
    [ "$status" -eq 1 ]
    no_leak "$output"
    # A refused reveal is not logged as a reveal.
    [ ! -s "$AUDIT" ]
    run "$SECRET" creds -n "$NS" --key password --reveal <<< "creds"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$MARKER"* ]] || false
    grep -q "reveal secret $NS/creds key password" "$AUDIT"
    # The prompt goes to stderr: stdout stays the value alone.
    [ "$("$SECRET" creds -n "$NS" --key password --reveal 2>/dev/null <<< "creds")" = "$MARKER" ]
    # The listing needs no confirmation.
    run "$SECRET" creds -n "$NS" --plain < /dev/null
    [ "$status" -eq 0 ]
    [ "$(row password)" = $'password\t18\ttext\t••••••••' ]
}

@test "secret: read-only mode still allows a reveal, and audits it" {
    require_kind
    KLI_READONLY=1 run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$status" -eq 0 ]
    [ "$output" = "$MARKER" ]
    grep -q "reveal secret $NS/creds key password" "$AUDIT"
    write_config 'readonly_contexts=kind-kli-*'
    run "$SECRET" creds -n "$NS" --key username --reveal
    [ "$status" -eq 0 ]
    [ "$output" = "admin" ]
}

@test "secret: --copy sends the value to the clipboard and prints none of it" {
    require_kind
    use_fake_pbcopy
    run "$SECRET" creds -n "$NS" --key password --copy
    [ "$status" -eq 0 ]
    [ "$output" = "Copied password (18 bytes) to the clipboard." ]
    [ "$(cat "$CLIP_FILE")" = "$MARKER" ]
    [ "$(wc -c < "$CLIP_FILE" | tr -d ' ')" -eq 18 ]
    grep -q "copy secret $NS/creds key password" "$AUDIT"
    no_leak "$(cat "$AUDIT")"
    rm -f "$CLIP_FILE" "$AUDIT"
    KLI_NO_CLIPBOARD=1 run "$SECRET" creds -n "$NS" --key password --copy
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"no clipboard tool found"* ]] || false
    [ ! -e "$CLIP_FILE" ]
    [ ! -s "$AUDIT" ]
    write_config 'prod_patterns=kind-kli-*'
    run "$SECRET" creds -n "$NS" --key password --copy <<< "nope"
    [ "$status" -eq 1 ]
    [ ! -e "$CLIP_FILE" ]
    [ ! -s "$AUDIT" ]
    run "$SECRET" creds -n "$NS" --key password --copy <<< "creds"
    [ "$status" -eq 0 ]
    [ "$(cat "$CLIP_FILE")" = "$MARKER" ]
    no_leak "$output"
}

@test "secret: usage errors are one line" {
    run "$SECRET" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: kli-secret <name>"* ]] || false
    run "$SECRET" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    run "$SECRET" creds -n "$NS" --reveal
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"--reveal needs --key"* ]] || false
    run "$SECRET" creds -n "$NS" --key password
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    no_leak "$output"
    run "$SECRET" creds -n "$NS" --dump
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"unknown option --dump"* ]] || false
}

@test "secret: a secret without data lists no key" {
    require_kind
    run "$SECRET" hollow -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 2 ]
    [ "${lines[1]}" = $'KEY\tBYTES\tKIND\tVALUE' ]
    run "$SECRET" hollow -n "$NS" --key password --reveal
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *'no key "password"'* ]] || false
}

@test "secret: the preview shows metadata and the workloads, never the value" {
    require_kind
    wait_for 30 sh -c "kubectl get pods -n $NS -l app=app -o name | grep -q pod/"
    run "$SECRET" --preview "$NS" creds password
    [ "$status" -eq 0 ]
    no_leak "$output"
    local text
    text=$(printf '%s\n' "$output" | strip_ansi)
    grep -q 'type  *Opaque' <<< "$text"
    grep -q 'created  *20[0-9][0-9]-' <<< "$text"
    grep -q 'size  *18 bytes' <<< "$text"
    grep -q 'kind  *text' <<< "$text"
    grep -q 'audit log' <<< "$text"
    if command -v jq >/dev/null; then
        grep -q 'Deployment/app (volume, envFrom)' <<< "$text"
    fi
    KLI_NO_JQ=1 KLI_NO_CACHE=1 run "$SECRET" --preview "$NS" creds password
    [ "$status" -eq 0 ]
    no_leak "$output"
    [[ "$output" == *"install jq"* ]] || false
    run "$SECRET" --preview "$NS" hollow password
    [ "$status" -eq 0 ]
    if command -v jq >/dev/null; then
        [[ "$output" == *"no pod of $NS uses this secret"* ]] || false
    fi
    command -v openssl >/dev/null || skip "openssl not installed: certificate preview not checked"
    run "$SECRET" --preview "$NS" creds tls.crt
    [ "$status" -eq 0 ]
    grep -q 'subject=.*kli-secret-test' <<< "$output"
    grep -q 'notAfter=' <<< "$output"
    ! grep -q 'BEGIN CERTIFICATE' <<< "$output" || false
    run "$SECRET" --preview "$NS" creds tls.key
    [[ "$output" == *"private-key"* ]] || false
    ! grep -q 'BEGIN' <<< "$output" || false
}

@test "secret: interactive list is masked, enter reveals through the audited path" {
    require_kind
    command -v script >/dev/null || skip "script(1) not installed"
    use_fzf_fake
    # --expect answer: key line (empty = enter), then the row.
    fzf_answer '\n  password               18  text         ••••••••'
    run tty_run "$SECRET" creds -n "$NS"
    [ "$status" -eq 0 ]
    grep -q "reveal secret $NS/creds key password" "$AUDIT"
    no_leak "$(cat "$AUDIT")"
    # Screen 1 is the list: masked rows, the audit notice in the border.
    grep -q 'password  *18  *text  *••••••••' "$FZF_FAKE_DIR/call-1.stdin"
    grep -q 'blob.bin  *7  *binary' "$FZF_FAKE_DIR/call-1.stdin"
    no_leak "$(cat "$FZF_FAKE_DIR/call-1.stdin")"
    grep -q -- '--border-label=.*enter: reveal.*written to the audit log' "$FZF_FAKE_DIR/call-1.args"
    grep -q -- "--header-label= SECRET $NS/creds" "$FZF_FAKE_DIR/call-1.args"
    grep -q -- '--expect=ctrl-y' "$FZF_FAKE_DIR/call-1.args"
    # Screen 2 is the view: the value arrives on its stdin, never in an argument.
    grep -q -- '--header-label= SECRET creds · password ' "$FZF_FAKE_DIR/call-2.args"
    [ "$(cat "$FZF_FAKE_DIR/call-2.stdin")" = "$MARKER" ]
    local f
    for f in "$FZF_FAKE_DIR"/call-*.args; do
        no_leak "$(cat "$f")"
    done
    # Back on the list afterwards (screen 3), and nothing of the value was
    # written to the terminal outside the view.
    [ -f "$FZF_FAKE_DIR/call-3.args" ]
    no_leak "$output"
}

@test "secret: interactive ctrl-y copies, esc leaves with 0, prod asks first" {
    require_kind
    command -v script >/dev/null || skip "script(1) not installed"
    use_fzf_fake
    use_fake_pbcopy
    run tty_run "$SECRET" creds -n "$NS"
    [ "$status" -eq 0 ]
    [ ! -s "$AUDIT" ]
    [ -f "$FZF_FAKE_DIR/call-1.args" ]
    [ ! -f "$FZF_FAKE_DIR/call-2.args" ]
    fzf_answer 'ctrl-y\n  password               18  text         ••••••••'
    run tty_run "$SECRET" creds -n "$NS"
    [ "$status" -eq 0 ]
    [ "$(cat "$CLIP_FILE")" = "$MARKER" ]
    grep -q "copy secret $NS/creds key password" "$AUDIT"
    [[ "$output" == *"Copied password (18 bytes) to the clipboard."* ]] || false
    no_leak "$output"
    # Prod, nobody types the name: no view, no audit line.
    rm -f "$AUDIT" "$FZF_FAKE_DIR"/call-*
    write_config 'prod_patterns=kind-kli-*'
    fzf_answer '\n  password               18  text         ••••••••'
    run tty_run "$SECRET" creds -n "$NS"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Type the resource name (creds)"* ]] || false
    [[ "$output" == *"Cancelled"* ]] || false
    [ ! -s "$AUDIT" ]
    no_leak "$output"
    grep -q -- '--border-label=.*PROD' "$FZF_FAKE_DIR/call-1.args"
    ! grep -q -- 'SECRET creds · password' "$FZF_FAKE_DIR"/call-*.args || false
}

@test "secret: no value ever reaches a process argument list" {
    require_kind
    # Every external tool the module can start is wrapped to log its argv.
    local shims="$BATS_TEST_TMPDIR/shims" t real
    export ARGV_LOG="$BATS_TEST_TMPDIR/argv.log"
    mkdir -p "$shims"
    for t in kubectl openssl base64 jq tr wc iconv sed awk tail cat sort; do
        real=$(command -v "$t") || continue
        printf '#!/bin/bash\nprintf "%%s\\n" "%s $*" >> "$ARGV_LOG"\nexec "%s" "$@"\n' "$t" "$real" > "$shims/$t"
        chmod +x "$shims/$t"
    done
    printf '#!/bin/bash\nprintf "%%s\\n" "pbcopy $*" >> "$ARGV_LOG"\ncat > "$CLIP_FILE"\n' > "$shims/pbcopy"
    chmod +x "$shims/pbcopy"
    export CLIP_FILE="$BATS_TEST_TMPDIR/clipboard"
    local old_path="$PATH"
    export PATH="$shims:$PATH"
    run "$SECRET" creds -n "$NS" --plain
    [ "$status" -eq 0 ]
    run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$output" = "$MARKER" ]
    run "$SECRET" creds -n "$NS" --key password --copy
    [ "$status" -eq 0 ]
    run "$SECRET" --preview "$NS" creds password
    [ "$status" -eq 0 ]
    KLI_NO_OPENSSL=1 KLI_NO_JQ=1 run "$SECRET" creds -n "$NS" --key password --reveal
    [ "$output" = "$MARKER" ]
    export PATH="$old_path"
    # The log is real: the tools were seen, with their arguments.
    grep -q '^kubectl get secret creds' "$ARGV_LOG"
    grep -q '^pbcopy' "$ARGV_LOG"
    grep -Eq '^(openssl base64|base64 )' "$ARGV_LOG"
    no_leak "$(cat "$ARGV_LOG")"
    ! grep -q 'admin' "$ARGV_LOG" || false
    ! grep -q 'line one' "$ARGV_LOG" || false
}

@test "secret: in the source, a value only flows through printf pipes" {
    # Lines that expand a variable holding a value (base64 or decoded).
    local uses bad
    uses=$(grep -nE '\$\{?(S_B64|S_RAW|b64|val|v)[^A-Za-z0-9_]' "$SECRET" | \
        grep -vE '^[0-9]+:([[:space:]]*#|SECRET_LIST_TPL=)')
    [ "$(printf '%s\n' "$uses" | grep -c .)" -ge 10 ]
    # Allowed: the printf builtin feeding a pipe, shell tests and assignments,
    # case, and calls to the module's own functions (builtins, not processes).
    bad=$(printf '%s\n' "$uses" | grep -vE \
        -e 'printf .%s(\\n)?. "\$(S_B64|S_RAW|b64|val)" \|' \
        -e '\[\[ [^]]*"\$(S_B64|b64|val)"' \
        -e '^[0-9]+:[[:space:]]*(S_TYPE|S_B64|b64)=' \
        -e 'case "\$val" in' \
        -e 'secret_(classify|is_binary|bytes|binary_line) "\$(S_B64|b64|v)"' || true)
    [ -z "$bad" ] || { echo "value used outside a pipe:"; echo "$bad"; false; }
    # No here-string carries a value (bash writes those to a temp file), no
    # temp file at all, no tracing.
    ! grep -n '<<<' "$SECRET" || false
    ! grep -n 'mktemp' "$SECRET" || false
    ! grep -nE 'set -x|xtrace' "$SECRET" || false
}
