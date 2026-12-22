#!/usr/bin/env bats
# Learn slice against the kind test cluster: learn mode, concept cards,
# YAML explain, manifest generator, quiz, audit browser and cheat sheet.

load ../lib/helpers

GEN_NS="t-learn-gen"

setup_file() {
    kubectl config current-context 2>/dev/null | grep -q '^kind-' || return 0
    kubectl create namespace "$GEN_NS" >/dev/null 2>&1 || true
}

teardown_file() {
    kubectl config current-context 2>/dev/null | grep -q '^kind-' || return 0
    kubectl delete namespace "$GEN_NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
}

setup() { setup_kli_env; }

# --- F22 ---------------------------------------------------------------------

@test "learn mode: the breakdown is shown before the command output" {
    require_kind
    KLI_LEARN=1 run "$KLI" -n hpa --resource deployments --instance web --action get
    [ "$status" -eq 0 ]
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"Executing: kubectl get deployments web -n hpa"* ]] || false
    breakdown=$(printf '%s\n' "$out" | grep -n 'What this command does' | head -n 1 | cut -d: -f1)
    nsline=$(printf '%s\n' "$out" | grep -n 'namespace to act in: "hpa"' | head -n 1 | cut -d: -f1)
    table=$(printf '%s\n' "$out" | grep -n '^NAME .*READY' | head -n 1 | cut -d: -f1)
    [ -n "$breakdown" ] && [ -n "$nsline" ] && [ -n "$table" ]
    [ "$breakdown" -lt "$nsline" ]
    [ "$nsline" -lt "$table" ]
}

@test "learn mode: learn=on in the config explains, off does not" {
    require_kind
    write_config "learn=on"
    run "$KLI" -n hpa --resource deployments --instance web --action get --output yaml
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"What this command does"* ]] || false
    [[ "$out" == *"-o yaml"*"full object as YAML"* ]] || false
    write_config "learn=off"
    run "$KLI" -n hpa --resource deployments --instance web --action get
    [[ "$output" != *"What this command does"* ]] || false
}

# --- F29 ---------------------------------------------------------------------

@test "concept card: shown above the live list in the RESOURCE step preview" {
    require_kind
    run bash "$KLI_ROOT/libexec/kli-engine" get deployments '' hpa
    out=$(printf '%s\n' "$output" | strip_ansi)
    card=$(printf '%s\n' "$out" | grep -n 'Deployment (deploy)' | cut -d: -f1)
    live=$(printf '%s\n' "$out" | grep -n 'Live deployments in hpa' | cut -d: -f1)
    [ -n "$card" ] && [ -n "$live" ] && [ "$card" -lt "$live" ]
    [[ "$out" == *"https://kubernetes.io/docs/concepts/workloads/controllers/deployment/"* ]] || false
    [[ "$out" =~ web[[:space:]]+2/2 ]] || false
}

@test "concept card: short names and other verbs; types without a card still list" {
    require_kind
    run bash "$KLI_ROOT/libexec/kli-engine" describe pvc '' pvc-pending
    [[ "$output" == *"PersistentVolumeClaim (pvc)"* ]] || false
    [[ "$output" == *"orphan"* ]] || false
    run bash "$KLI_ROOT/libexec/kli-engine" get endpoints '' hpa
    [ "$status" -eq 0 ]
    [[ "$output" != *"Docs:"* ]] || false
    [[ "$output" == *"Live endpoints"* ]] || false
}

# --- F27 ---------------------------------------------------------------------

@test "yaml explain: limits line resolves to the right field and explain text" {
    require_kind
    line=$(kubectl get deployments fat -n overprovisioned -o yaml | grep -n '^ *limits:' | head -n 1 | cut -d: -f1)
    [ -n "$line" ]
    run "$KLI_ROOT/libexec/kli-yaml" deployments fat -n overprovisioned --path-at "$line" --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"path: spec.template.spec.containers.resources.limits"* ]] || false
    [[ "$output" == *"command: kubectl explain deployments.spec.template.spec.containers.resources.limits --api-version=apps/v1"* ]] || false
    [[ "$output" == *"Limits describes"* ]] || false
}

@test "yaml explain: a key below a free-form map falls back to the map itself" {
    require_kind
    line=$(kubectl get deployments fat -n overprovisioned -o yaml | grep -n '^ *limits:' | head -n 1 | cut -d: -f1)
    run "$KLI_ROOT/libexec/kli-yaml" deployments fat -n overprovisioned --path-at "$((line + 1))" --plain
    [[ "$output" == *"path: spec.template.spec.containers.resources.limits"* ]] || false
    [[ "$output" == *"Limits describes"* ]] || false
    # Service spec.selector is a plain map: no hardcoded rule, the resolver walks up.
    line=$(kubectl get service lb-nowhere -n idle -o yaml | grep -n '^  selector:' | cut -d: -f1)
    run "$KLI_ROOT/libexec/kli-yaml" services lb-nowhere -n idle --path-at "$((line + 1))" --plain
    [[ "$output" == *"path: spec.selector"* ]] || false
    [[ "$output" == *"FIELD: selector"* ]] || false
}

@test "yaml explain: top-level key, CRD, plain listing, missing object" {
    require_kind
    run "$KLI_ROOT/libexec/kli-yaml" deployments fat -n overprovisioned --path-at 2 --plain
    [[ "$output" == *"path: kind"* ]] || false
    [[ "$output" == *"FIELD: kind"* ]] || false
    line=$(kubectl get rollouts canary-demo -n rollouts -o yaml | grep -n '^  strategy:' | cut -d: -f1)
    run "$KLI_ROOT/libexec/kli-yaml" rollouts canary-demo -n rollouts --path-at "$line" --plain
    [[ "$output" == *"path: spec.strategy"* ]] || false
    [[ "$output" == *"--api-version=argoproj.io/v1alpha1"* ]] || false
    [[ "$output" == *"KIND:       Rollout"* ]] || false
    run "$KLI_ROOT/libexec/kli-yaml" deployments fat -n overprovisioned --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == 1$'\t'apiVersion$'\t'"apiVersion: apps/v1" ]] || false
    printf '%s\n' "$output" | grep -q "spec.template.spec.containers.resources.requests"
    run "$KLI_ROOT/libexec/kli-yaml" deployments nope -n overprovisioned --plain
    [ "$status" -eq 1 ]
    [[ "$output" == *"Cannot read deployments/nope"* ]] || false
    [ "${#lines[@]}" -eq 1 ]
}

@test "yaml explain: preview sub-mode used by fzf" {
    require_kind
    kubectl get deployments fat -n overprovisioned -o yaml > "$BATS_TEST_TMPDIR/o.yaml"
    line=$(grep -n '^ *limits:' "$BATS_TEST_TMPDIR/o.yaml" | head -n 1 | cut -d: -f1)
    run "$KLI_ROOT/libexec/kli-yaml" --preview "$BATS_TEST_TMPDIR/o.yaml" deployments apps/v1 "$line"
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"deployments.spec.template.spec.containers.resources.limits"* ]] || false
    [[ "$out" == *"Limits describes"* ]] || false
    # Second call is served from the cache: same text.
    run "$KLI_ROOT/libexec/kli-yaml" --preview "$BATS_TEST_TMPDIR/o.yaml" deployments apps/v1 "$line"
    [[ "$output" == *"Limits describes"* ]] || false
    ls "$KLI_STATE_DIR/cache" | grep -q explain-deployments
}

# --- F28 ---------------------------------------------------------------------

gen_ok() {
    local file="$1"
    [ -s "$file" ]
    run kubectl apply --dry-run=server -f "$file"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [[ "$output" == *"(server dry run)"* ]] || false
}

@test "gen: deployment passes a server dry-run and nothing is applied" {
    require_kind
    out="$BATS_TEST_TMPDIR/x.yaml"
    run "$KLI_ROOT/libexec/kli-gen" deployment --name web --image nginx:1.27 --replicas 2 --port 80 --namespace "$GEN_NS" --out "$out"
    [ "$status" -eq 0 ]
    shown=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$shown" == *"Executing: kubectl create deployment web --image=nginx:1.27 --replicas=2 --port=80 -n $GEN_NS --dry-run=client -o yaml"* ]] || false
    [[ "$shown" == *"Nothing was applied"* ]] || false
    grep -q 'replicas: 2' "$out"
    grep -q "namespace: $GEN_NS" "$out"
    gen_ok "$out"
    [ -z "$(kubectl get deployments -n "$GEN_NS" -o name)" ]
    grep -q 'kubectl create deployment web' "$KLI_STATE_DIR/audit.log"
}

@test "gen: service (ClusterIP and NodePort)" {
    require_kind
    run "$KLI_ROOT/libexec/kli-gen" service --name web --tcp 80:8080 -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/s.yaml"
    [ "$status" -eq 0 ]
    grep -q 'type: ClusterIP' "$BATS_TEST_TMPDIR/s.yaml"
    grep -q 'targetPort: 8080' "$BATS_TEST_TMPDIR/s.yaml"
    gen_ok "$BATS_TEST_TMPDIR/s.yaml"
    run "$KLI_ROOT/libexec/kli-gen" svc --name web --tcp 80:8080 --type NodePort -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/n.yaml"
    [ "$status" -eq 0 ]
    grep -q 'type: NodePort' "$BATS_TEST_TMPDIR/n.yaml"
    gen_ok "$BATS_TEST_TMPDIR/n.yaml"
}

@test "gen: ingress" {
    require_kind
    run "$KLI_ROOT/libexec/kli-gen" ingress --name web --rule "example.com/*=web:80" -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/i.yaml"
    [ "$status" -eq 0 ]
    grep -q 'host: example.com' "$BATS_TEST_TMPDIR/i.yaml"
    grep -q 'pathType: Prefix' "$BATS_TEST_TMPDIR/i.yaml"
    gen_ok "$BATS_TEST_TMPDIR/i.yaml"
}

@test "gen: configmap" {
    require_kind
    run "$KLI_ROOT/libexec/kli-gen" configmap --name cfg --from-literal k=v --from-literal mode=fast -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/c.yaml"
    [ "$status" -eq 0 ]
    grep -q 'mode: fast' "$BATS_TEST_TMPDIR/c.yaml"
    gen_ok "$BATS_TEST_TMPDIR/c.yaml"
}

@test "gen: secret is valid, and its values reach neither the terminal nor the audit log" {
    require_kind
    out="$BATS_TEST_TMPDIR/s.yaml"
    KLI_LEARN=1 run "$KLI_ROOT/libexec/kli-gen" secret --name s --from-literal "password=hunter2 and more" -n "$GEN_NS" --out "$out"
    [ "$status" -eq 0 ]
    [[ "$output" != *"hunter2"* ]] || false
    [[ "$output" == *"--from-literal=password=REDACTED"* ]] || false
    [[ "$output" == *"base64-encoded, not encrypted"* ]] || false
    gen_ok "$out"
    grep -q 'kind: Secret' "$out"
    [ "$(grep 'password:' "$out" | awk '{print $2}' | base64 -d 2>/dev/null || grep 'password:' "$out" | awk '{print $2}' | base64 -D)" = "hunter2 and more" ]
    if grep -q 'hunter2' "$KLI_STATE_DIR/audit.log"; then echo "secret value in the audit log"; return 1; fi
    grep -q 'kubectl create secret generic s' "$KLI_STATE_DIR/audit.log"
}

@test "gen: job and cronjob with a command" {
    require_kind
    run "$KLI_ROOT/libexec/kli-gen" job --name j --image busybox -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/j.yaml" -- sh -c 'echo hi'
    [ "$status" -eq 0 ]
    grep -q 'kind: Job' "$BATS_TEST_TMPDIR/j.yaml"
    grep -q 'echo hi' "$BATS_TEST_TMPDIR/j.yaml"
    gen_ok "$BATS_TEST_TMPDIR/j.yaml"
    run "$KLI_ROOT/libexec/kli-gen" cronjob --name c --image busybox --schedule "*/5 * * * *" -n "$GEN_NS" --out "$BATS_TEST_TMPDIR/cj.yaml" -- echo hi
    [ "$status" -eq 0 ]
    grep -q "schedule: '\*/5 \* \* \* \*'" "$BATS_TEST_TMPDIR/cj.yaml"
    gen_ok "$BATS_TEST_TMPDIR/cj.yaml"
}

@test "gen: every other kind passes a server dry-run, nothing is created" {
    require_kind
    d="$BATS_TEST_TMPDIR"
    openssl req -x509 -newkey rsa:2048 -nodes -keyout "$d/tls.key" -out "$d/tls.crt" -days 1 -subj "/CN=kli" >/dev/null 2>&1 || skip "openssl missing"
    g() { local f="$d/$1.yaml"; shift; run "$KLI_ROOT/libexec/kli-gen" --out "$f" "$@"; [ "$status" -eq 0 ] || { echo "$output"; return 1; }; gen_ok "$f"; }
    g sts statefulset --name db --image postgres:16 --replicas 2 --port 5432 --storage 1Gi -n "$GEN_NS"
    grep -q 'volumeClaimTemplates:' "$d/sts.yaml"
    g sts2 sts --name db2 --image postgres:16 -n "$GEN_NS"
    g ds daemonset --name agent --image busybox --port 9100 -n "$GEN_NS"
    g pod pod --name tool --image busybox --restart Never -n "$GEN_NS" -- sleep 60
    grep -q -- '- sleep' "$d/pod.yaml"
    g np1 networkpolicy --name deny-in -n "$GEN_NS"
    ! grep -q 'ingress:' "$d/np1.yaml"
    g np2 netpol --name allow --pod-selector app=web --from-selector role=fe --port 80 -n "$GEN_NS"
    g np3 netpol --name from-only --from-selector role=fe -n "$GEN_NS"
    g np4 netpol --name port-only --port 443 -n "$GEN_NS"
    g pvc pvc --name data --storage 1Gi -n "$GEN_NS"
    g hpa hpa --name web --target deployment/web --min 2 --max 6 --cpu-percent 70 -n "$GEN_NS"
    g pdb pdb --name web --selector app=web --max-unavailable 25% -n "$GEN_NS"
    g sa serviceaccount --name robot -n "$GEN_NS"
    g role role --name reader --verb get,list --resource pods -n "$GEN_NS"
    g crole clusterrole --name kli-test-reader --verb get --resource nodes
    g rb rolebinding --name rb --clusterrole view --serviceaccount "$GEN_NS:robot" -n "$GEN_NS"
    g crb clusterrolebinding --name kli-test-crb --clusterrole view --group devs
    g ns namespace --name kli-test-gen-ns
    g quota quota --name q --hard pods=10 -n "$GEN_NS"
    g pc priorityclass --name kli-test-high --value 1000
    g tls tls-secret --name cert --cert "$d/tls.crt" --key "$d/tls.key" -n "$GEN_NS"
    run "$KLI_ROOT/libexec/kli-gen" docker-registry --name pull --docker-server ghcr.io --docker-username me --docker-password s3cr3t-tok -n "$GEN_NS" --out "$d/reg.yaml"
    [ "$status" -eq 0 ]
    [[ "$output" != *"s3cr3t-tok"* ]] || false
    gen_ok "$d/reg.yaml"
    if grep -q 's3cr3t-tok' "$KLI_STATE_DIR/audit.log"; then echo "registry password in the audit log"; return 1; fi
    # Dry runs only: nothing reached the cluster.
    [ -z "$(kubectl get statefulsets,daemonsets,pods,networkpolicies,pvc,hpa,pdb,roles,rolebindings,resourcequotas -n "$GEN_NS" -o name 2>/dev/null)" ]
    ! kubectl get namespace kli-test-gen-ns >/dev/null 2>&1
    ! kubectl get priorityclass kli-test-high >/dev/null 2>&1
}

@test "gen: --out - prints only YAML; existing file needs --force; kubectl errors are short" {
    require_kind
    run bash -c "'$KLI_ROOT/libexec/kli-gen' configmap --name cfg --from-literal k=v --out - 2>/dev/null"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "apiVersion: v1" ]
    out="$BATS_TEST_TMPDIR/x.yaml"
    "$KLI_ROOT/libexec/kli-gen" configmap --name cfg --out "$out" >/dev/null
    run "$KLI_ROOT/libexec/kli-gen" configmap --name cfg --out "$out"
    [ "$status" -eq 1 ]
    [[ "$output" == *"already exists"* ]] || false
    run "$KLI_ROOT/libexec/kli-gen" configmap --name cfg --out "$out" --force
    [ "$status" -eq 0 ]
    run "$KLI_ROOT/libexec/kli-gen" service --name web --tcp not-a-port --out "$BATS_TEST_TMPDIR/bad.yaml"
    [ "$status" -eq 1 ]
    [[ "$output" == *"kubectl refused these values"* ]] || false
    [ ! -e "$BATS_TEST_TMPDIR/bad.yaml" ]
}

@test "gen: reachable through kli gen" {
    require_kind
    run "$KLI" gen configmap --name via-kli --from-literal a=b --out "$BATS_TEST_TMPDIR/k.yaml"
    [ "$status" -eq 0 ]
    gen_ok "$BATS_TEST_TMPDIR/k.yaml"
}

# --- F23 ---------------------------------------------------------------------

@test "quiz: questions are built from the live cluster" {
    require_kind
    run "$KLI_ROOT/libexec/kli-quiz" --plain --count 50 --seed 7
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -ge 40 ]
    # Every expected command is really accepted by its own validator.
    while IFS=$'\t' read -r id mode question expected; do
        "$KLI_ROOT/libexec/kli-quiz" --check "$expected" "$expected" >/dev/null || { echo "self-check failed: $id"; return 1; }
    done <<< "$output"
    run "$KLI_ROOT/libexec/kli-quiz" --plain --only logs-previous --count 1
    [[ "$output" == *"logs-previous"$'\t'ro$'\t'*"--previous"* ]] || false
    run "$KLI_ROOT/libexec/kli-quiz" --plain --only logs-container --count 1
    [[ "$output" == *"logs-container"$'\t'ro$'\t'*"duo in namespace multi-container"*"-c sidecar"* ]] || false
    run "$KLI_ROOT/libexec/kli-quiz" --plain --only scale-deploy --count 1
    [[ "$output" == *"scale-deploy"$'\t'mut$'\t'* ]] || false
}

@test "quiz: every generated family that fits the cluster gives a valid read-only question" {
    require_kind
    local fam n=0
    for fam in $("$KLI_ROOT/libexec/kli-quiz" --list | awk -F'\t' '$1 ~ /^g-/ { print $1 }'); do
        run "$KLI_ROOT/libexec/kli-quiz" --plain --only "$fam" --count 1 --seed 5
        [ "$status" -eq 0 ]
        [ -z "$output" ] && continue
        n=$((n + 1))
        IFS=$'\t' read -r id mode question expected <<< "$output"
        [ "$id" = "$fam" ] && [ "$mode" = ro ]
        [[ "$question" != *"{"*"}"* || "$fam" == g-jsonpath-* ]] || { echo "unfilled placeholder: $question"; false; }
        [[ "$expected" == kubectl\ * ]] || false
        "$KLI_ROOT/libexec/kli-quiz" --check "$expected" "$expected" >/dev/null || { echo "self-check failed: $fam"; false; }
    done
    # The test cluster has pods, deployments, services, labels, nodes.
    [ "$n" -ge 20 ]
}

@test "quiz: --level 3 asks hard questions; the same answers twice are not asked" {
    require_kind
    run "$KLI_ROOT/libexec/kli-quiz" --plain --count 8 --level 3 --seed 11
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 8 ]
    [ -z "$(printf '%s\n' "$output" | cut -f4 | sort | uniq -d)" ]
    levels=$("$KLI_ROOT/libexec/kli-quiz" --list | awk -F'\t' '{ print $1, $3 }')
    while IFS=$'\t' read -r id _; do
        [ "$(awk -v i="$id" '$1 == i { print $2 }' <<< "$levels")" = 3 ] || { echo "$id is not level 3"; false; }
    done <<< "$output"
    run "$KLI_ROOT/libexec/kli-quiz" --plain --level 4
    [ "$status" -eq 2 ]
}

@test "quiz: same seed, same questions" {
    require_kind
    a=$("$KLI_ROOT/libexec/kli-quiz" --plain --count 5 --seed 42 | cut -f1)
    b=$("$KLI_ROOT/libexec/kli-quiz" --plain --count 5 --seed 42 | cut -f1)
    [ -n "$a" ] && [ "$a" = "$b" ]
    [ "$(printf '%s\n' "$a" | wc -l | tr -d ' ')" -eq 5 ]
}

@test "quiz: prod and read-only contexts only get read-only questions" {
    require_kind
    KLI_TEST_CONTEXT=gke_acme_europe-west4_prod-1 run "$KLI_ROOT/libexec/kli-quiz" --plain --count 50
    [ "${#lines[@]}" -ge 15 ]
    [ -z "$(printf '%s\n' "$output" | awk -F'\t' '$2 != "ro"')" ]
    KLI_READONLY=1 run "$KLI_ROOT/libexec/kli-quiz" --plain --count 50
    [ -z "$(printf '%s\n' "$output" | awk -F'\t' '$2 != "ro"')" ]
    run "$KLI_ROOT/libexec/kli-quiz" --plain --count 50 --read-only
    [ -z "$(printf '%s\n' "$output" | awk -F'\t' '$2 != "ro"')" ]
}

@test "quiz: an equivalent answer is accepted, never run nor audited; score is shown" {
    require_kind
    run bash -c "printf 'k get po --all-namespaces\n' | '$KLI_ROOT/libexec/kli-quiz' --only get-pods-all --count 1"
    [ "$status" -eq 0 ]
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"Question 1/1"* ]] || false
    [[ "$out" == *"Correct."* ]] || false
    [[ "$out" == *"Nothing is run"* ]] || false
    [[ "$out" != *"Executing:"* ]] || false
    [[ "$out" == *"Score: 1/1"* ]] || false
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

@test "quiz: a wrong answer shows the expected command with its breakdown and is not run" {
    require_kind
    run bash -c "printf 'kubectl delete pods --all -A\n' | '$KLI_ROOT/libexec/kli-quiz' --only get-pods-all --count 1"
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"Not quite. Expected: kubectl get pods -A"* ]] || false
    [[ "$out" == *"What this command does"* ]] || false
    [[ "$out" == *"across all namespaces"* ]] || false
    [[ "$out" != *"Executing:"* ]] || false
    [[ "$out" == *"Score: 0/1"* ]] || false
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

@test "quiz: a right answer to a mutating question changes nothing and asks nothing" {
    require_kind
    expected=$("$KLI_ROOT/libexec/kli-quiz" --plain --only scale-deploy --count 1 --seed 3 | cut -f4)
    [ -n "$expected" ]
    before=$(kubectl get deployments -A -o jsonpath='{range .items[*]}{.metadata.name}={.spec.replicas} {end}')
    # Only the answer: no confirmation is read, so "y" never reaches anything.
    run bash -c "printf '%s\ny\n' '$expected' | '$KLI_ROOT/libexec/kli-quiz' --only scale-deploy --count 1 --seed 3"
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"Correct."* ]] || false
    [[ "$out" != *"Executing:"* && "$out" != *"Run it for real"* ]] || false
    [ "$(kubectl get deployments -A -o jsonpath='{range .items[*]}{.metadata.name}={.spec.replicas} {end}')" = "$before" ]
    [ ! -e "$KLI_STATE_DIR/audit.log" ]
}

@test "quiz: the source never runs an answer" {
    # No kli_run, no execution of the reply: the quiz only compares.
    ! grep -nE 'kli_run|ARGV\[|eval |exec "\$|kubectl "\$\{?(reply|KLI_WORDS)' "$KLI_ROOT/libexec/kli-quiz" || false
}

# --- F05 / F26 ---------------------------------------------------------------

@test "audit and cheat sheet: a session shows up, anonymized" {
    require_kind
    "$KLI" -n hpa --resource deployments --instance web --action get >/dev/null
    "$KLI" -n hpa --resource deployments --instance web --action get --output yaml >/dev/null
    "$KLI" -n overprovisioned --resource deployments --instance fat --action get >/dev/null
    "$KLI" -n crashloop --resource deployments --instance crasher --action describe >/dev/null

    run "$KLI" audit --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 4 ]
    [[ "${lines[0]}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z$'\t'kind-kli-test$'\t'hpa$'\t'0$'\t'"kubectl get deployments web -n hpa"$ ]] || false

    run "$KLI" -n crashloop audit --plain
    [ "${#lines[@]}" -eq 1 ]

    run "$KLI" cheatsheet
    [ "$status" -eq 0 ]
    [[ "$output" == *'- `kubectl get deployments <name> -n <namespace>` (2x)'* ]] || false
    [[ "$output" == *'- `kubectl get deployments <name> -n <namespace> -o yaml` (1x)'* ]] || false
    [[ "$output" == *'- `kubectl describe deployments <name> -n <namespace>` (1x)'* ]] || false
    for leak in web hpa fat overprovisioned crasher crashloop kind-kli-test; do
        if printf '%s\n' "$output" | grep -qw -- "$leak"; then echo "leaked: $leak"; return 1; fi
    done

    run "$KLI" cheatsheet --export "$BATS_TEST_TMPDIR/cheat.md"
    [ "$status" -eq 0 ]
    grep -q 'kubectl describe deployments <name> -n <namespace>' "$BATS_TEST_TMPDIR/cheat.md"
}

@test "audit: empty log is one clear line" {
    require_kind
    run "$KLI" audit --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"no command recorded yet"* ]] || false
}
