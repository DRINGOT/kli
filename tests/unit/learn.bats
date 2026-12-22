#!/usr/bin/env bats
# Learn slice: explain-cmd, concept cards, cheat sheet anonymizer, YAML paths,
# quiz validator, generator argv, lab guards and pack loader. No cluster.

load ../lib/helpers

setup() {
    setup_kli_env
    DATA="$KLI_ROOT/tests/unit/data/learn"
}

# bats ignores a failing "! cmd" unless it is the last line of a test.
refute() { if "$@"; then return 1; fi; }

engine() { bash "$KLI_ROOT/libexec/kli-engine" "$@" | strip_ansi; }
src() { SCRIPT_DIR="$KLI_ROOT/libexec"; KLI_SOURCE_ONLY=1; source "$KLI_ROOT/libexec/$1"; }

# --- F22 explain-cmd ---------------------------------------------------------

@test "explain-cmd: get with namespace and output" {
    run engine explain-cmd kubectl get deployments web -n hpa -o yaml
    [ "$status" -eq 0 ]
    [[ "$output" == *"What this command does"* ]] || false
    [[ "$output" =~ get[[:space:]]+verb:\ list ]] || false
    [[ "$output" =~ deployments[[:space:]]+resource\ type ]] || false
    [[ "$output" =~ web[[:space:]]+resource\ name ]] || false
    [[ "$output" == *'-n hpa'*'namespace to act in: "hpa"'* ]] || false
    [[ "$output" == *'-o yaml'*'full object as YAML'* ]] || false
}

@test "explain-cmd: logs flags, -f is follow for logs" {
    run engine explain-cmd kubectl logs crasher-1 -n crashloop --previous --tail=20 -c app -f --since 5m
    [[ "$output" =~ crasher-1[[:space:]]+pod\ name ]] || false
    [[ "$output" == *"--previous"*"previous instance of the container"* ]] || false
    [[ "$output" == *"--tail=20"*"last 20 lines"* ]] || false
    [[ "$output" == *"-c app"*'container to target: "app"'* ]] || false
    [[ "$output" =~ -f[[:space:]]+stream\ new\ log\ lines ]] || false
    [[ "$output" == *"--since 5m"*"newer than 5m"* ]] || false
}

@test "explain-cmd: -f is a file for apply" {
    run engine explain-cmd kubectl apply -f app.yaml --dry-run=server
    [[ "$output" == *"-f app.yaml"*"read the manifest from this file"* ]] || false
    [[ "$output" == *"--dry-run=server"*"persist nothing"* ]] || false
}

@test "explain-cmd: exec -it and the -- separator" {
    run engine explain-cmd kubectl exec -it web-1 -n shop -- sh -c 'echo hi'
    [[ "$output" == *"-it"*"-i keeps stdin open, -t allocates a terminal"* ]] || false
    [[ "$output" == *"--"*"runs inside the container"* ]] || false
    [[ "$output" == *"sh -c echo hi"*"command and its arguments"* ]] || false
}

@test "explain-cmd: rollout subcommands, scale, port-forward" {
    run engine explain-cmd kubectl rollout undo deployment/web -n shop
    [[ "$output" == *"undo"*"roll back to the previous revision"* ]] || false
    [[ "$output" == *'deployment/web'*'the deployment named "web"'* ]] || false
    run engine explain-cmd kubectl scale deployments web --replicas=3 -n hpa
    [[ "$output" == *"--replicas=3"*"desired number of pods: 3"* ]] || false
    run engine explain-cmd kubectl port-forward svc/web 8080:80 -n hpa
    [[ "$output" == *"8080:80"*"localhost:8080 → port 80"* ]] || false
}

@test "explain-cmd: drain, debug, patch, create job --from" {
    run engine explain-cmd kubectl drain node-1 --ignore-daemonsets --delete-emptydir-data
    [[ "$output" == *"--ignore-daemonsets"*"DaemonSet pods cannot be evicted"* ]] || false
    [[ "$output" == *"--delete-emptydir-data"*"that data is lost"* ]] || false
    run engine explain-cmd kubectl debug -it web-1 --image=busybox --target=app -n shop
    [[ "$output" == *"--image=busybox"*"image of the debug container"* ]] || false
    [[ "$output" == *"--target=app"*"process namespace"* ]] || false
    run engine explain-cmd kubectl patch deployments web --type=merge -p '{"spec":{"replicas":2}}' -n shop
    [[ "$output" == *"--type=merge"*"JSON merge patch"* ]] || false
    [[ "$output" == *"the patch itself"* ]] || false
    run engine explain-cmd kubectl create job run-now --from=cronjob/nightly -n batch
    [[ "$output" == *"--from=cronjob/nightly"*'CronJob "nightly"'* ]] || false
}

@test "explain-cmd: -A, -l, --field-selector, --sort-by, attached -oyaml" {
    run engine explain-cmd kubectl get events -A --field-selector type=Warning --sort-by=.lastTimestamp -l app=web -oyaml
    [[ "$output" == *"-A"*"across all namespaces"* ]] || false
    [[ "$output" == *"--field-selector type=Warning"*"filtered server-side"* ]] || false
    [[ "$output" == *"--sort-by=.lastTimestamp"*"sort the list"* ]] || false
    [[ "$output" == *"-l app=web"*"labels match"* ]] || false
    [[ "$output" == *"-oyaml"*"full object as YAML"* ]] || false
}

@test "explain-cmd: unknown flags and verbs get a neutral pointer to --help" {
    run engine explain-cmd kubectl get pods --frobnicate=7
    [[ "$output" =~ --frobnicate=7[[:space:]]+see\ kubectl\ get\ --help ]] || false
    run engine explain-cmd kubectl frob things
    [[ "$output" =~ frob[[:space:]]+verb:\ see\ kubectl\ frob\ --help ]] || false
}

@test "explain-cmd: non-kubectl commands are not guessed" {
    run engine explain-cmd gcloud container clusters list
    [[ "$output" == *"not a kubectl command"* ]] || false
}

@test "explain-line: splits a quoted command line without evaluating it" {
    run engine explain-line "kubectl exec web -- sh -c 'echo \$(touch $BATS_TEST_TMPDIR/pwned)'"
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
    [[ "$output" == *"command and its arguments"* ]] || false
}

@test "kli_split_words: quotes and escapes" {
    src kli-engine
    kli_split_words "kubectl patch x -p '{\"a\": 1}' --flag=\"b c\" d\\ e"
    [ "${#KLI_WORDS[@]}" -eq 7 ]
    [ "${KLI_WORDS[4]}" = '{"a": 1}' ]
    [ "${KLI_WORDS[5]}" = '--flag=b c' ]
    [ "${KLI_WORDS[6]}" = 'd e' ]
}

@test "action pages: doctor and debug exist, existing pages have a Flags block" {
    run engine action doctor
    [[ "$output" == *"DOCTOR"* && "$output" == *"Flags:"* ]]
    run engine action debug
    [[ "$output" == *"DEBUG"* && "$output" == *"--target=<container>"* ]]
    for verb in get describe logs edit top exec delete explain rollout port-forward events scale; do
        run engine action "$verb"
        [[ "$output" == *"Flags:"* ]] || { echo "no Flags block for $verb"; return 1; }
    done
}

# --- F29 concept cards -------------------------------------------------------

@test "concept cards: one per core resource, with an official doc link" {
    for f in pod replicaset deployment statefulset daemonset service ingress configmap secret \
        persistentvolumeclaim horizontalpodautoscaler poddisruptionbudget job cronjob namespace; do
        [ -s "$KLI_ROOT/share/concepts/$f.txt" ] || { echo "missing $f"; return 1; }
        grep -q '^Docs: https://kubernetes.io/docs/concepts/' "$KLI_ROOT/share/concepts/$f.txt"
    done
}

@test "concept: plural, singular and short names map to the same card" {
    src kli-engine
    [ "$(concept_key pods)" = pod ]
    [ "$(concept_key po)" = pod ]
    [ "$(concept_key deploy)" = deployment ]
    [ "$(concept_key deployments.apps)" = deployment ]
    [ "$(concept_key pvc)" = persistentvolumeclaim ]
    [ "$(concept_key persistentvolumeclaims)" = persistentvolumeclaim ]
    [ "$(concept_key hpa)" = horizontalpodautoscaler ]
    [ "$(concept_key poddisruptionbudgets)" = poddisruptionbudget ]
    [ "$(concept_key Ingress)" = ingress ]
    [ -z "$(concept_key widgets)" ]
}

@test "concept: card is printed, unknown type gets one clear line" {
    run engine concept hpa
    [[ "$output" == *"HorizontalPodAutoscaler (hpa)"* ]] || false
    [[ "$output" == *"Docs: https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/"* ]] || false
    run engine concept widgets
    [ "$status" -eq 0 ]
    [[ "$output" == *"No concept card for widgets"* ]] || false
}

# --- F26 cheat sheet ---------------------------------------------------------

@test "anonymizer: names become placeholders" {
    src kli-audit
    run audit_anonymize <<'EOF'
kubectl logs crasher-7d9f-abcde -n crashloop --previous
kubectl scale deployments web --replicas=3 -n hpa
kubectl get po -n checkout
kubectl rollout restart deploy/invoice-api --namespace=billing
kubectl exec -it invoice-api-5c7d8 -n billing -c proxy -- sh
kubectl exec invoice-api-5c7d8 -n billing -- sh -c 'curl -H token=hunter2 http://vault.internal'
kubectl port-forward svc/invoice-api 8080:80 -n billing
kubectl patch deployments invoice-api -n billing --type=merge -p '{"spec":{"replicas":5}}'
kubectl drain gke-pool-1-abcd --ignore-daemonsets --delete-emptydir-data
kubectl create job nightly-manual --from=cronjob/nightly-export -n billing
kubectl get widgets.acme.io special-widget -n billing -o jsonpath='{.spec.owner}'
kubectl get pods -nbilling -l app=invoice-api --mystery=invoice-secret -oyaml
kubectl --context gke_acme-prod_europe-west4_payments get nodes
gcloud container clusters list --project acme-prod
EOF
    [ "${lines[0]}" = 'kubectl logs <pod> -n <namespace> --previous' ]
    [ "${lines[1]}" = 'kubectl scale deployments <name> --replicas=<n> -n <namespace>' ]
    [ "${lines[2]}" = 'kubectl get pods -n <namespace>' ]
    [ "${lines[3]}" = 'kubectl rollout restart deployments/<name> --namespace=<namespace>' ]
    [ "${lines[4]}" = 'kubectl exec -it <pod> -n <namespace> -c <container> -- sh' ]
    [ "${lines[5]}" = 'kubectl exec <pod> -n <namespace> -- <command>' ]
    [ "${lines[6]}" = 'kubectl port-forward services/<name> <local-port>:<remote-port> -n <namespace>' ]
    [ "${lines[7]}" = 'kubectl patch deployments <name> -n <namespace> --type=merge -p <patch>' ]
    [ "${lines[8]}" = 'kubectl drain <node> --ignore-daemonsets --delete-emptydir-data' ]
    [ "${lines[9]}" = 'kubectl create job <name> --from=cronjob/<cronjob> -n <namespace>' ]
    [ "${lines[10]}" = 'kubectl get <resource> <name> -n <namespace> -o jsonpath=<template>' ]
    [ "${lines[11]}" = 'kubectl get pods -n <namespace> -l <selector> --mystery=<value> -o yaml' ]
    [ "${lines[12]}" = 'kubectl --context <context> get nodes' ]
    # Non-kubectl commands are dropped (empty line, filtered by bats).
    [ "${#lines[@]}" -eq 13 ]
}

@test "cheatsheet: sample audit log, grouped by verb, counted, nothing leaks" {
    run bash "$KLI_ROOT/libexec/kli-audit" --cheatsheet --file "$DATA/audit.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"# kubectl cheat sheet"* ]] || false
    [[ "$output" == *"## get (8)"* ]] || false
    [[ "$output" == *'- `kubectl get pods -n <namespace>` (3x)'* ]] || false
    [[ "$output" == *'- `kubectl logs <pod> -n <namespace> --previous` (2x)'* ]] || false
    [[ "$output" == *'- `kubectl scale deployments <name> --replicas=<n> -n <namespace>` (1x)'* ]] || false
    # The most used verb comes first.
    first=$(printf '%s\n' "$output" | grep '^## ' | head -n 1)
    [ "$first" = "## get (8)" ]
    for leak in crasher crashloop billing checkout invoice gke- acme nightly hunter2 vault special-widget db-creds sidecar-proxy payments busybox 8080; do
        if printf '%s\n' "$output" | grep -q -- "$leak"; then
            echo "leaked: $leak"; return 1
        fi
    done
}

@test "cheatsheet: --export writes the markdown file" {
    run bash "$KLI_ROOT/libexec/kli-audit" --cheatsheet --export "$BATS_TEST_TMPDIR/cs.md" --file "$DATA/audit.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Cheat sheet written"* ]] || false
    grep -q '^# kubectl cheat sheet' "$BATS_TEST_TMPDIR/cs.md"
    grep -q 'kubectl drain <node>' "$BATS_TEST_TMPDIR/cs.md"
}

@test "cheatsheet: empty history gives one clear line" {
    run bash "$KLI_ROOT/libexec/kli-audit" --cheatsheet
    [ "$status" -eq 0 ]
    [[ "$output" == *"No kubectl command recorded yet"* ]] || false
}

# --- F05 audit browser -------------------------------------------------------

@test "audit --plain: prints the log; -n filters; missing log is one clear line" {
    run bash "$KLI_ROOT/libexec/kli-audit" --plain --file "$DATA/audit.log"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 26 ]
    run bash "$KLI_ROOT/libexec/kli-audit" --plain --file "$DATA/audit.log" -n hpa
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"kubectl scale deployments web"* ]] || false
    run bash "$KLI_ROOT/libexec/kli-audit" --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"no command recorded yet"* ]] || false
}

@test "audit --list: newest first, --preview shows the breakdown" {
    run bash "$KLI_ROOT/libexec/kli-audit" --list --file "$DATA/audit.log"
    [[ "${lines[0]}" == 26$'\t'* ]] || false
    [[ "${lines[25]}" == 1$'\t'* ]] || false
    run bash "$KLI_ROOT/libexec/kli-audit" --preview 3 --file "$DATA/audit.log"
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"kubectl scale deployments web --replicas=3 -n hpa"* ]] || false
    [[ "$out" == *"desired number of pods: 3"* ]] || false
}

# --- F27 YAML paths ----------------------------------------------------------

@test "yaml_path_at: top-level, nested maps, list items" {
    src kli-yaml
    f="$DATA/sample.yaml"
    [ "$(yaml_path_at "$f" 1)" = "apiVersion" ]
    [ "$(yaml_path_at "$f" 12)" = "spec.replicas" ]
    [ "$(yaml_path_at "$f" 19)" = "spec.template.spec.containers.name" ]
    [ "$(yaml_path_at "$f" 20)" = "spec.template.spec.containers.image" ]
    [ "$(yaml_path_at "$f" 29)" = "spec.template.spec.containers.env.valueFrom.configMapKeyRef.key" ]
    [ "$(yaml_path_at "$f" 31)" = "spec.template.spec.containers.resources.limits" ]
    # Second list item, then a list indented under its key.
    [ "$(yaml_path_at "$f" 35)" = "spec.template.spec.containers.name" ]
    [ "$(yaml_path_at "$f" 38)" = "spec.template.spec.containers.ports.protocol" ]
    # Back out of the list.
    [ "$(yaml_path_at "$f" 39)" = "spec.template.spec.restartPolicy" ]
    [ "$(yaml_path_at "$f" 48)" = "status.conditions.type" ]
}

@test "yaml_path_at: scalar list items, block scalars, folded strings, comments" {
    src kli-yaml
    f="$DATA/sample.yaml"
    # '- "echo a: b"' is a value, not a key.
    [ "$(yaml_path_at "$f" 24)" = "spec.template.spec.containers.command" ]
    # Inside a | block: the path of the key that owns the block.
    [ "$(yaml_path_at "$f" 8)" = "metadata.annotations.kubectl.kubernetes.io/last-applied-configuration" ]
    [ "$(yaml_paths "$f" | awk -F'\t' '$1 == 8 { print $3 }')" = "block" ]
    # The key after the block is parsed normally again.
    [ "$(yaml_path_at "$f" 9)" = "metadata.name" ]
    # Multi-line double-quoted value and >- block.
    [ "$(yaml_path_at "$f" 41)" = "spec.template.spec.description" ]
    [ "$(yaml_path_at "$f" 42)" = "spec.template.spec.dnsPolicy" ]
    [ "$(yaml_path_at "$f" 47)" = "status.conditions.message" ]
    # Quoted key containing ': '.
    [ "$(yaml_path_at "$f" 10)" = "metadata.quoted.key/with: colon" ]
    # Blank, comment, document separator; a new document starts from scratch.
    [ -z "$(yaml_path_at "$f" 49)" ]
    [ -z "$(yaml_path_at "$f" 50)" ]
    [ -z "$(yaml_path_at "$f" 51)" ]
    [ "$(yaml_path_at "$f" 52)" = "kind" ]
}

@test "yaml_field_path: stops at free-form maps" {
    src kli-yaml
    [ "$(yaml_field_path spec.template.spec.containers.resources.limits.cpu)" = "spec.template.spec.containers.resources.limits" ]
    [ "$(yaml_field_path metadata.annotations.deployment.kubernetes.io/revision)" = "metadata.annotations" ]
    [ "$(yaml_field_path spec.selector.matchLabels.app)" = "spec.selector.matchLabels" ]
    [ "$(yaml_field_path spec.replicas)" = "spec.replicas" ]
    [ "$(yaml_field_path data.key)" = "data" ]
}

@test "yaml_explain_args: resource, path and api version" {
    src kli-yaml
    run yaml_explain_args deployments.apps spec.replicas apps/v1
    [ "${lines[2]}" = "deployments.spec.replicas" ]
    [ "${lines[3]}" = "--api-version=apps/v1" ]
    run yaml_explain_args pods "" ""
    [ "${lines[2]}" = "pods" ]
    [ "${#lines[@]}" -eq 3 ]
}

# --- F23 quiz validator ------------------------------------------------------

@test "quiz: at least 20 templates, unique ids, well-formed" {
    run bash "$KLI_ROOT/libexec/kli-quiz" --list
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -ge 20 ]
    [ "$(printf '%s\n' "$output" | cut -f1 | sort -u | wc -l | tr -d ' ')" -eq "${#lines[@]}" ]
    src kli-quiz
    bad=$(quiz_templates | awk -F'|' 'NF != 6 || ($2 != "ro" && $2 != "mut") || $5 !~ /^kubectl /')
    [ -z "$bad" ]
}

@test "quiz generator: families well-formed, read-only, known sources" {
    src kli-quiz
    bad=$(quiz_families | awk -F'|' 'NF != 7 || $2 !~ /^[123]$/ || $6 !~ /^kubectl / || $6 ~ /kubectl (delete|scale|apply|edit|patch|create|cordon|drain|rollout (restart|undo))/')
    [ -z "$bad" ] || { echo "$bad"; false; }
    [ -z "$(quiz_families | cut -d'|' -f1 | sort | uniq -d)" ]
    for s in $(quiz_families | cut -d'|' -f3 | sort -u); do
        grep -qE "^ +$s\)" "$KLI_ROOT/libexec/kli-quiz" || { echo "unknown source $s"; false; }
    done
    [ "$(quiz_families | wc -l | tr -d ' ')" -ge 25 ]
}

@test "quiz generator: a choice fills question and answer, the same rand gives the same question" {
    src kli-quiz
    QUIZ_TMP="$BATS_TEST_TMPDIR"
    line=$(quiz_families | grep '^g-tail|')
    quiz_source() { echo "shop|web-1|-|-"; }
    a=$(quiz_generate "$line" 12345)
    b=$(quiz_generate "$line" 12345)
    [ "$a" = "$b" ]
    IFS='|' read -r id mode q ans why <<< "$a"
    [ "$id" = g-tail ] && [ "$mode" = ro ]
    n=${ans##*--tail=}
    [[ "$q" == *"last $n log lines of pod web-1 in namespace shop"* ]] || false
    [ "$ans" = "kubectl logs web-1 -n shop --tail=$n" ]
}

@test "quiz_mark: the wrong parts of the answer, the fix in the expected command" {
    src kli-quiz
    m() { quiz_mark "$1" "$2" '[' ']'; }
    # A wrong name only: aliases and flag spellings are not marked.
    [ "$(m 'kubectl describe svc flink-manager -n data' 'kubectl describe services flink-taskmanager -n data')" = "kubectl describe svc [flink-manager] -n data" ]
    [ "$(m 'kubectl describe services flink-taskmanager -n data' 'kubectl describe svc flink-manager -n data')" = "kubectl describe services [flink-taskmanager] -n data" ]
    # Equivalent commands: nothing marked.
    [ "$(m 'kubectl get pods -A' 'k get po --all-namespaces')" = "kubectl get pods -A" ]
    [ "$(m 'k get deploy/coredns -n kube-system' 'kubectl get deployment coredns --namespace=kube-system')" = "k get deploy/coredns -n kube-system" ]
    # Same flag, other value: the value only. Wrong verb, missing flag.
    [ "$(m 'kubectl get deployment coredns -n kube-system -o yaml' 'kubectl get deploy coredns -n default -o json')" = "kubectl get deployment coredns -n [kube-system] -o [yaml]" ]
    [ "$(m 'kubectl top nodes' 'kubectl get nodes')" = "kubectl [top] nodes" ]
    [ "$(m 'kubectl logs web-1 -n hpa --previous' 'kubectl logs web-1 -n hpa')" = "kubectl logs web-1 -n hpa [--previous]" ]
    # Quotes are kept as written; the command after -- is one part.
    [ "$(m "kubectl get pods -o jsonpath='{.items[*].metadata.name}'" "kubectl get pods -o jsonpath='{.items[0].metadata.name}'")" = "kubectl get pods -o [jsonpath='{.items[*].metadata.name}']" ]
    [ "$(m 'kubectl exec -it web -- sh' 'kubectl exec -it web -- bash')" = "kubectl exec -it web [--] [sh]" ]
}

@test "quiz_normalize: canonical form" {
    src kli-quiz
    [ "$(quiz_normalize 'k -n foo get po -oyaml')" = "kubectl get pods --namespace=foo --output=yaml" ]
    [ "$(quiz_normalize 'kubectl get pod/web --namespace=foo --output yaml')" = "kubectl get pods web --namespace=foo --output=yaml" ]
    [ "$(quiz_normalize 'kubectl exec -it web -- sh -c "ls -l"')" = "kubectl exec web --stdin --tty -- sh -c ls -l" ]
}

@test "quiz_equivalent: namespace flag anywhere and in every spelling" {
    src kli-quiz
    quiz_equivalent 'kubectl get pods -n shop' 'kubectl -n shop get pods'
    quiz_equivalent 'kubectl get pods -n shop' 'kubectl get pods --namespace=shop'
    quiz_equivalent 'kubectl get pods -n shop' 'kubectl get --namespace shop pods'
    quiz_equivalent 'kubectl get pods -n shop' 'kubectl get pods -nshop'
    refute quiz_equivalent 'kubectl get pods -n shop' 'kubectl get pods -n other'
    refute quiz_equivalent 'kubectl get pods -n shop' 'kubectl get pods'
}

@test "quiz_equivalent: resource aliases" {
    src kli-quiz
    quiz_equivalent 'kubectl get pods' 'kubectl get pod'
    quiz_equivalent 'kubectl get pods' 'kubectl get po'
    quiz_equivalent 'kubectl get deployments' 'kubectl get deploy'
    quiz_equivalent 'kubectl get deployments' 'kubectl get deployment'
    quiz_equivalent 'kubectl get services' 'kubectl get svc'
    quiz_equivalent 'kubectl get hpa web' 'kubectl get horizontalpodautoscalers web'
    quiz_equivalent 'kubectl get pods,services' 'kubectl get svc,po'
    quiz_equivalent 'kubectl top pods' 'kubectl top pod'
    quiz_equivalent 'kubectl explain deployment.spec.strategy' 'kubectl explain deploy.spec.strategy'
    refute quiz_equivalent 'kubectl get pods' 'kubectl get deployments'
}

@test "quiz_equivalent: type/name versus type name" {
    src kli-quiz
    quiz_equivalent 'kubectl describe pod web-1' 'kubectl describe pod/web-1'
    quiz_equivalent 'kubectl describe pod web-1' 'kubectl describe po web-1'
    quiz_equivalent 'kubectl rollout restart deployment/web' 'kubectl rollout restart deploy web'
    quiz_equivalent 'kubectl logs web-1' 'kubectl logs pod/web-1'
    quiz_equivalent 'kubectl logs deployment/web' 'kubectl logs deploy/web'
    quiz_equivalent 'kubectl cordon node-1' 'kubectl cordon node/node-1'
    refute quiz_equivalent 'kubectl logs web-1' 'kubectl logs deploy/web-1'
    refute quiz_equivalent 'kubectl describe pod web-1' 'kubectl describe pod web-2'
}

@test "quiz_equivalent: output, replicas, container, booleans, flag order" {
    src kli-quiz
    quiz_equivalent 'kubectl get pod x -o yaml' 'kubectl get pod x --output=yaml'
    quiz_equivalent 'kubectl get pod x -o yaml' 'kubectl get pod x -oyaml'
    quiz_equivalent 'kubectl get pod x -o yaml' 'kubectl get pod x -o=yaml'
    quiz_equivalent 'kubectl scale deployment web --replicas=3' 'kubectl scale deployment web --replicas 3'
    quiz_equivalent 'kubectl scale deployment web --replicas=3 -n hpa' 'k scale --replicas 3 deploy/web --namespace hpa'
    quiz_equivalent 'kubectl logs x -c app' 'kubectl logs x --container=app'
    quiz_equivalent 'kubectl logs x --previous' 'kubectl logs x -p'
    quiz_equivalent 'kubectl logs x --previous' 'kubectl logs x --previous=true'
    quiz_equivalent 'kubectl logs x --tail=20 -n a' 'kubectl logs -n a --tail 20 x'
    quiz_equivalent 'kubectl get pods -A' 'kubectl get pods --all-namespaces'
    quiz_equivalent 'kubectl exec -it x -- sh' 'kubectl exec -t -i x -- sh'
    quiz_equivalent 'kubectl get events --sort-by=.lastTimestamp' "kubectl get events --sort-by '{.lastTimestamp}'"
    quiz_equivalent 'kubectl get pods -l app=web,tier=db' 'kubectl get pods --selector tier=db,app=web'
    refute quiz_equivalent 'kubectl get pod x -o yaml' 'kubectl get pod x -o json'
    refute quiz_equivalent 'kubectl scale deployment web --replicas=3' 'kubectl scale deployment web --replicas=4'
    refute quiz_equivalent 'kubectl logs x --previous' 'kubectl logs x'
    refute quiz_equivalent 'kubectl exec -it x -- sh' 'kubectl exec -it x -- bash'
    refute quiz_equivalent 'kubectl logs x -c app' 'kubectl logs x -c sidecar'
}

@test "quiz_check: alternates, empty answers, kubectl optional" {
    src kli-quiz
    quiz_check 'kubectl get events --sort-by=.lastTimestamp ;; kubectl get events --sort-by=.metadata.creationTimestamp' \
        'kubectl get ev --sort-by=.metadata.creationTimestamp'
    quiz_check 'kubectl get pods -A' 'get po -A'
    refute quiz_check 'kubectl get pods -A' ''
    refute quiz_check 'kubectl get pods -A' '   '
    refute quiz_check 'kubectl get pods -A' 'kubectl delete pods -A'
}

@test "quiz --check: exit code and normalized forms" {
    run bash "$KLI_ROOT/libexec/kli-quiz" --check 'kubectl scale deployment web --replicas=3 -n hpa' 'k scale deploy/web -n hpa --replicas 3'
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "equivalent" ]] || false
    run bash "$KLI_ROOT/libexec/kli-quiz" --check 'kubectl get pods -n a' 'kubectl get pods -n b'
    [ "$status" -eq 1 ]
    [[ "${lines[0]}" == "different" ]] || false
    [[ "$output" == *"--namespace=a"* && "$output" == *"--namespace=b"* ]]
}

# --- F28 generator -----------------------------------------------------------

gen_reset() {
    G_KIND=""; G_NAME=""; G_NS=""; G_IMAGE=""; G_REPLICAS=""; G_PORT=""; G_TYPE=""; G_EXTERNAL=""
    G_CLASS=""; G_SCHEDULE=""; G_RESTART=""
    G_TCP=(); G_RULES=(); G_LITERALS=(); G_FILES=(); G_CMD=()
    G_ENV=(); G_USERS=(); G_GROUPS=(); G_SAS=()
    G_CERT=""; G_KEY=""; G_DOCKER_SERVER=""; G_DOCKER_USER=""; G_DOCKER_PASSWORD=""; G_DOCKER_EMAIL=""
    G_VERB=""; G_RESOURCE=""; G_RESOURCE_NAME=""; G_ROLE=""; G_CLUSTERROLE=""
    G_HARD=""; G_SCOPES=""; G_VALUE=""; G_GLOBAL_DEFAULT=0; G_PREEMPTION=""; G_DESCRIPTION=""
    G_SELECTOR=""; G_MIN_AVAILABLE=""; G_MAX_UNAVAILABLE=""
    G_SERVICE_NAME=""; G_STORAGE=""; G_ACCESS_MODE=""; G_STORAGE_CLASS=""
    G_POD_SELECTOR=""; G_FROM_SELECTOR=""; G_TARGET=""; G_MIN=""; G_MAX=""; G_CPU=""
}

@test "gen_build: argv per kind" {
    src kli-gen; gen_reset
    G_KIND=deployment; G_NAME=web; G_IMAGE=nginx:1.27; G_REPLICAS=2; G_PORT=80; G_NS=shop
    gen_build
    [ "${GEN_ARGV[*]}" = "kubectl create deployment web --image=nginx:1.27 --replicas=2 --port=80 -n shop --dry-run=client -o yaml" ]
    gen_reset; G_KIND=service; G_NAME=web; G_TCP=(80:8080); G_TYPE=NodePort
    gen_build
    [ "${GEN_ARGV[*]}" = "kubectl create service nodeport web --tcp=80:8080 --dry-run=client -o yaml" ]
    gen_reset; G_KIND=cronjob; G_NAME=c; G_IMAGE=busybox; G_SCHEDULE="*/5 * * * *"; G_CMD=(echo hi)
    gen_build
    [ "${GEN_ARGV[5]}" = "--schedule=*/5 * * * *" ]
    [ "${GEN_ARGV[*]: -3}" = "-- echo hi" ]
}

@test "gen_build: secret values are masked in the displayed command only" {
    src kli-gen; gen_reset
    G_KIND=secret; G_NAME=db; G_LITERALS=("password=hunter2 with space" "user=admin")
    gen_build
    [[ "${GEN_ARGV[*]}" == *"--from-literal=password=hunter2 with space"* ]] || false
    [[ "${GEN_SHOWN[*]}" != *"hunter2"* ]] || false
    [[ "${GEN_SHOWN[*]}" != *"admin"* ]] || false
    [[ "${GEN_SHOWN[*]}" == *"--from-literal=password=REDACTED"* ]] || false
}

@test "gen_build: missing or invalid values are refused with one line" {
    src kli-gen
    gen_reset; G_KIND=deployment; G_NAME=web
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"needs --image"* ]]
    gen_reset; G_KIND=deployment; G_NAME="Bad_Name"; G_IMAGE=x
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"--name is required"* ]]
    gen_reset; G_KIND=cronjob; G_NAME=c; G_IMAGE=x
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"needs --schedule"* ]]
    gen_reset; G_KIND=service; G_NAME=s
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"--tcp"* ]]
    gen_reset; G_KIND=ingress; G_NAME=i
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"--rule"* ]]
    gen_reset; G_KIND=deployment; G_NAME=web; G_IMAGE=x; G_REPLICAS=many
    run gen_build; [ "$status" -eq 2 ]
}

@test "gen: every kind of the picker is known, with a usage line" {
    src kli-gen
    for k in $(gen_kind_rows | cut -f1); do
        [ "$(gen_kind "$k")" = "$k" ] || { echo "picker kind $k unknown to gen_kind"; return 1; }
        [[ " $GEN_KINDS " == *" $k "* ]] || { echo "$k missing from GEN_KINDS"; return 1; }
        grep -qE "^#   ([a-z, -]*[ ,])?$k( |,|$)" "$KLI_ROOT/libexec/kli-gen" || { echo "$k missing from the usage"; return 1; }
    done
    [ "$(gen_kind_rows | wc -l | tr -d ' ')" -eq "$(echo $GEN_KINDS | wc -w | tr -d ' ')" ]
}

@test "gen_build: kubectl generators, cluster scope, masked registry password" {
    src kli-gen
    gen_reset; G_KIND=pod; G_NAME=t; G_IMAGE=busybox; G_NS=x; G_CMD=(sleep 1)
    gen_build
    [ "${GEN_ARGV[*]:0:4}" = "kubectl run t --image=busybox" ]
    [ "${GEN_ARGV[*]: -4}" = "--command -- sleep 1" ]
    gen_reset; G_KIND=namespace; G_NAME=team; G_NS=ignored
    gen_build
    [ "${GEN_ARGV[*]}" = "kubectl create namespace team --dry-run=client -o yaml" ]
    # The registry password is never on kubectl's command line: it goes
    # through a private file, removed with its directory.
    gen_reset; G_KIND=docker-registry; G_NAME=r; G_DOCKER_SERVER=s; G_DOCKER_USER=u; G_DOCKER_PASSWORD='p "w'
    gen_build
    [[ "${GEN_ARGV[*]}" != *'p "w'* && "${GEN_SHOWN[*]}" != *'p "w'* ]] || false
    [[ "${GEN_ARGV[*]}" == *"--type=kubernetes.io/dockerconfigjson --from-file=.dockerconfigjson=$GEN_DOCKERCFG"* ]] || false
    [ "$(stat -c %a "$GEN_DOCKERCFG" 2>/dev/null || stat -f %Lp "$GEN_DOCKERCFG")" = 600 ]
    grep -q '"password":"p \\"w"' "$GEN_DOCKERCFG"
    rm -rf "$GEN_DOCKERCFG_DIR"
    # A namespace goes into the templates as is: it must be a DNS label.
    gen_reset; G_KIND=pvc; G_NAME=d; G_STORAGE=1Gi; G_NS='team: a'
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"not a valid namespace"* ]]
    gen_reset; G_KIND=rolebinding; G_NAME=b; G_ROLE=r; G_CLUSTERROLE=c; G_USERS=(a)
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"one of them"* ]]
    gen_reset; G_KIND=rolebinding; G_NAME=b; G_ROLE=r
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"needs a subject"* ]]
    gen_reset; G_KIND=pdb; G_NAME=p; G_SELECTOR=app=a
    run gen_build; [ "$status" -eq 2 ]
}

@test "gen_template: the fields of each template kind" {
    src kli-gen
    gen_reset; G_KIND=statefulset; G_NAME=db; G_IMAGE=postgres:16; G_STORAGE=1Gi
    gen_build; y=$("${GEN_ARGV[@]}")
    [[ "$y" == *"kind: StatefulSet"* && "$y" == *"serviceName: db"* && "$y" == *"storage: 1Gi"* ]] || false
    gen_reset; G_KIND=daemonset; G_NAME=a; G_IMAGE=busybox
    gen_build; y=$("${GEN_ARGV[@]}")
    [[ "$y" == *"kind: DaemonSet"* && "$y" != *"replicas"* ]] || false
    gen_reset; G_KIND=networkpolicy; G_NAME=n; G_FROM_SELECTOR="role=fe,on=true"
    gen_build; y=$("${GEN_ARGV[@]}")
    [[ "$y" == *"podSelector: {}"* && "$y" == *'on: "true"'* ]] || false
    gen_reset; G_KIND=hpa; G_NAME=h; G_TARGET=sts/db; G_MAX=3
    gen_build; y=$("${GEN_ARGV[@]}")
    [[ "$y" == *"kind: StatefulSet"* && "$y" == *"maxReplicas: 3"* && "$y" == *"averageUtilization: 80"* ]] || false
    [ "${GEN_SHOWN[0]}" = "kli-gen" ]
    gen_reset; G_KIND=hpa; G_NAME=h; G_TARGET=pod/x; G_MAX=3
    run gen_build; [ "$status" -eq 2 ]
    gen_reset; G_KIND=pvc; G_NAME=p; G_STORAGE=lots
    run gen_build; [ "$status" -eq 2 ]
    gen_reset; G_KIND=networkpolicy; G_NAME=n; G_POD_SELECTOR="bad selector"
    run gen_build; [ "$status" -eq 2 ]
    # A command is quoted into the container; options a template cannot hold are refused.
    gen_reset; G_KIND=daemonset; G_NAME=a; G_IMAGE=busybox; G_CMD=(sh -c 'echo "hi"')
    gen_build; y=$("${GEN_ARGV[@]}")
    [[ "$y" == *'        - "echo \"hi\""'* ]] || false
    [ "${GEN_SHOWN[*]: -4}" = '-- sh -c echo "hi"' ]
    gen_reset; G_KIND=pvc; G_NAME=p; G_STORAGE=1Gi; G_CMD=(sleep 1)
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"takes no command"* ]]
    gen_reset; G_KIND=daemonset; G_NAME=a; G_IMAGE=busybox; G_REPLICAS=2
    run gen_build; [ "$status" -eq 2 ]; [[ "$output" == *"takes no --replicas"* ]]
}

@test "quiz_mark: glob characters in a token are compared as text" {
    src kli-quiz
    cd "$BATS_TEST_TMPDIR" && touch 'jsonpath={.items[a].name}'
    [ "$(quiz_mark "kubectl get pods -o jsonpath='{.items[*].name}'" "kubectl get pods -o jsonpath='{.items[a].name}'" '[' ']')" = "kubectl get pods -o [jsonpath='{.items[*].name}']" ]
    [ "$(quiz_mark "kubectl get pods -o jsonpath='{.items[*].name}'" "kubectl get pods -o jsonpath='{.items[*].name}'" '[' ']')" = "kubectl get pods -o jsonpath='{.items[*].name}'" ]
}

@test "kli-gen: unknown kind and unknown flag exit 2" {
    run bash "$KLI_ROOT/libexec/kli-gen" widget --name x
    [ "$status" -eq 2 ]
    run bash "$KLI_ROOT/libexec/kli-gen" deployment --name x --image y --bogus
    [ "$status" -eq 2 ]
}

# --- F24 / F25 lab -----------------------------------------------------------

lab() { bash "$KLI_ROOT/libexec/kli-lab" "$@"; }

@test "lab: every built-in scenario is complete, rated, and listed easy first" {
    run lab list --plain
    [ "$status" -eq 0 ]
    n=$(ls -d "$KLI_ROOT"/share/labs/*/ | wc -l | tr -d ' ')
    [ "${#lines[@]}" -eq "$n" ]
    [ "$n" -ge 100 ]
    for id in $(printf '%s\n' "$output" | cut -f1); do
        for f in setup.sh check.sh README.md hints.md solution.md scenario.conf; do
            [ -s "$KLI_ROOT/share/labs/$id/$f" ] || { echo "missing labs/$id/$f"; return 1; }
        done
        grep -q '^```bash' "$KLI_ROOT/share/labs/$id/solution.md" || { echo "$id: no bash block in solution.md"; return 1; }
        grep -q '^---$' "$KLI_ROOT/share/labs/$id/hints.md" || { echo "$id: hints.md has one hint"; return 1; }
        # Every kubectl call of a scenario script pins the lab context.
        bad=$(grep -h 'kubectl ' "$KLI_ROOT/share/labs/$id"/*.sh | grep -v -- '--context kind-kli-lab' || true)
        [ -z "$bad" ] || { echo "kubectl without the lab context in $id: $bad"; return 1; }
    done
    # Every scenario is rated, and the list goes easy, medium, hard.
    order=$(printf '%s\n' "$output" | cut -f3 | uniq | tr '\n' ' ')
    [ "$order" = "easy medium hard " ] || { echo "order: $order"; false; }
    # Each level has a real share of the scenarios.
    for l in easy medium hard; do
        [ "$(printf '%s\n' "$output" | awk -F'\t' -v l=$l '$3 == l' | wc -l | tr -d ' ')" -ge 25 ] || { echo "too few $l"; false; }
    done
}

@test "lab difficulty: the measured level backs the label" {
    # tests/lab-difficulty.sh scores each lab from its solution and from the
    # symptom recorded on kind by tests/lab-symptoms.sh. A new lab needs a
    # symptom line (run that script for it); a label two levels away from the
    # measure, or a drop in overall agreement, means: reread the scenario.
    run "$KLI_ROOT/tests/lab-difficulty.sh"
    [ "$status" -eq 0 ]
    rows=$(printf '%s\n' "$output" | tail -n +2)
    [ "$(printf '%s\n' "$rows" | wc -l | tr -d ' ')" -eq "$(ls -d "$KLI_ROOT"/share/labs/*/ | wc -l | tr -d ' ')" ]
    unknown=$(printf '%s\n' "$rows" | awk -F'\t' '$8 == "?" { print $1 }')
    [ -z "$unknown" ] || { echo "no recorded symptom: $unknown"; false; }
    far=$(printf '%s\n' "$rows" | awk -F'\t' '($2 == "easy" && $10 == "hard") || ($2 == "hard" && $10 == "easy") { print $1, $2, $10 }')
    [ -z "$far" ] || { echo "label two levels from the measure: $far"; false; }
    agree=$(printf '%s\n' "$rows" | awk -F'\t' '$2 == $10' | wc -l | tr -d ' ')
    total=$(printf '%s\n' "$rows" | wc -l | tr -d ' ')
    [ $((agree * 100 / total)) -ge 60 ] || { echo "agreement $agree/$total"; false; }
}

@test "lab difficulty: signals of known solutions" {
    run "$KLI_ROOT/tests/lab-difficulty.sh"
    # LOOK DEEP KINDS FIELDS STEPS for a one-line fix and for two faults.
    [[ "$output" == *$'image-typo\teasy\t1\t0\t1\t1\t1\t'* ]] || false
    [[ "$output" == *$'svc-two-faults\thard\t3\t2\t3\t3\t1\t'* ]] || false
    # Six security fields in one patch.
    [[ "$output" == *$'pod-security-restricted\thard\t1\t0\t1\t6\t1\t'* ]] || false
}

@test "lab: ids are safe path components" {
    src kli-lab
    lab_valid_id crashloop-env
    lab_valid_id cka-sample/probe-failing
    refute lab_valid_id ../etc
    refute lab_valid_id 'a/../b'
    refute lab_valid_id 'a/b/c'
    refute lab_valid_id '/abs'
    refute lab_valid_id 'UPPER'
    refute lab_valid_id 'a b'
    refute lab_valid_id ''
    refute lab_scenario_dir '../../etc'
    [ "$(lab_ns cka-sample/probe-failing)" = "lab-cka-sample-probe-failing" ]
}

@test "lab: hints are revealed one at a time" {
    src kli-lab
    f="$KLI_ROOT/share/labs/crashloop-env/hints.md"
    [ "$(lab_hint_count "$f")" -eq 3 ]
    [[ "$(lab_hint "$f" 1)" == "A crashing container"* ]] || false
    [[ "$(lab_hint "$f" 3)" == *"APP_MODE"* ]] || false
    [ -z "$(lab_hint "$f" 4)" ]
    mkdir -p "$KLI_STATE_DIR/lab"; echo crashloop-env > "$KLI_STATE_DIR/lab/current"
    run lab hint; [[ "$output" == *"Hint 1/3"* ]]
    run lab hint; [[ "$output" == *"Hint 2/3"* ]]
    run lab hint; [[ "$output" == *"Hint 3/3"* ]]
    run lab hint; [[ "$output" == *"No more hints"* ]]
}

@test "lab: solution --script extracts the bash blocks only" {
    mkdir -p "$KLI_STATE_DIR/lab"; echo missing-cm-key > "$KLI_STATE_DIR/lab/current"
    run lab solution --script
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 2 ]
    [[ "${lines[0]}" == "kubectl -n lab-missing-cm-key patch configmap app-config"* ]] || false
    [[ "${lines[1]}" == "kubectl -n lab-missing-cm-key rollout restart deployment/app" ]] || false
}

@test "lab: refuses a kubeconfig whose context is not kind-kli-lab" {
    export KLI_LAB_KUBECONFIG="$DATA/kubeconfig-prod"
    before=$(cksum < "$KLI_LAB_KUBECONFIG")
    mkdir -p "$KLI_STATE_DIR/lab"; echo crashloop-env > "$KLI_STATE_DIR/lab/current"
    run lab check
    [ "$status" -eq 3 ]
    [[ "$output" == *"Refused: labs only run on"*"kind-kli-lab"* ]] || false
    [[ "$output" == *"gke_acme-prod_europe-west4_payments"* ]] || false
    run lab start crashloop-env
    [ "$status" -ne 0 ]
    [[ "$output" == *"Refused"* ]] || false
    run lab reset
    [ "$status" -ne 0 ]
    [[ "$output" == *"Refused"* ]] || false
    run lab shell
    [ "$status" -ne 0 ]
    # The file was not rewritten by any of the attempts.
    [ "$(cksum < "$KLI_LAB_KUBECONFIG")" = "$before" ]
}

@test "lab: refuses a context named kind-kli-lab that is not a local cluster" {
    export KLI_LAB_KUBECONFIG="$DATA/kubeconfig-fake-lab"
    mkdir -p "$KLI_STATE_DIR/lab"; echo crashloop-env > "$KLI_STATE_DIR/lab/current"
    run lab check
    [ "$status" -eq 3 ]
    [[ "$output" == *"not a local kind cluster"* ]] || false
    src kli-lab
    run lab_run_script crashloop-env setup.sh
    [ "$status" -eq 3 ]
}

@test "lab: without a lab cluster, check says so in one line" {
    mkdir -p "$KLI_STATE_DIR/lab"; echo crashloop-env > "$KLI_STATE_DIR/lab/current"
    run lab check
    [ "$status" -ne 0 ]
    [[ "$output" == *"No lab cluster yet"* ]] || false
    rm "$KLI_STATE_DIR/lab/current"
    run lab check
    [[ "$output" == *"No scenario in progress"* ]] || false
}

@test "lab: missing docker or kind is one clear line" {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    for b in bash kubectl dirname readlink cat mkdir sed awk grep basename tr; do
        p=$(command -v "$b") && ln -s "$p" "$BATS_TEST_TMPDIR/bin/$b"
    done
    PATH="$BATS_TEST_TMPDIR/bin" run lab start crashloop-env
    [ "$status" -eq 1 ]
    [[ "$output" == *"kli lab needs"* ]] || false
    [ "${#lines[@]}" -eq 1 ]
}

@test "pack: the example pack is valid, three scenarios mapped to CKA domains" {
    src kli-lab
    run lab_validate_pack "$KLI_ROOT/share/packs/cka-sample"
    [ "$status" -eq 0 ]
    [ "$(lab_pack_scenarios "$KLI_ROOT/share/packs/cka-sample" | wc -l | tr -d ' ')" -eq 3 ]
    domains=$(cat "$KLI_ROOT"/share/packs/cka-sample/*/scenario.conf | grep '^domain=' | sort -u)
    [[ "$domains" == *"Troubleshooting"* ]] || false
    [[ "$domains" == *"Workloads & Scheduling"* ]] || false
    [[ "$domains" == *"Services & Networking"* ]] || false
}

@test "pack: invalid packs are refused (missing files, unsafe name, symlink, no manifest)" {
    src kli-lab
    run lab_validate_pack "$DATA/badpack-nofiles"
    [ "$status" -eq 1 ]
    [[ "$output" == *"missing"*"check.sh"* ]] || false
    run lab_validate_pack "$DATA/badpack-name"
    [ "$status" -eq 1 ]
    [[ "$output" == *"name must be"* ]] || false
    run lab_validate_pack "$BATS_TEST_TMPDIR"
    [ "$status" -eq 1 ]
    [[ "$output" == *"pack.conf not found"* ]] || false
    cp -R "$KLI_ROOT/share/packs/cka-sample" "$BATS_TEST_TMPDIR/linked"
    ln -s /etc/hosts "$BATS_TEST_TMPDIR/linked/probe-failing/extra"
    run lab_validate_pack "$BATS_TEST_TMPDIR/linked"
    [ "$status" -eq 1 ]
    [[ "$output" == *"symbolic links"* ]] || false
    cp -R "$KLI_ROOT/share/packs/cka-sample" "$BATS_TEST_TMPDIR/traversal"
    printf 'name=ok\nscenarios=../../outside\n' > "$BATS_TEST_TMPDIR/traversal/pack.conf"
    run lab_validate_pack "$BATS_TEST_TMPDIR/traversal"
    [ "$status" -eq 1 ]
    [[ "$output" == *"invalid scenario name"* ]] || false
}

@test "pack: install warns, needs confirmation, then lists pack scenarios" {
    run bash -c "echo n | bash '$KLI_ROOT/libexec/kli-lab' install '$KLI_ROOT/share/packs/cka-sample'"
    [ "$status" -ne 0 ]
    [[ "$output" == *"A pack is code"* ]] || false
    [ ! -d "$KLI_STATE_DIR/lab/packs/cka-sample" ]

    run bash -c "echo y | bash '$KLI_ROOT/libexec/kli-lab' install '$KLI_ROOT/share/packs/cka-sample'"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Installed"* ]] || false
    [ -f "$KLI_STATE_DIR/lab/packs/cka-sample/probe-failing/setup.sh" ]

    builtin=$(ls -d "$KLI_ROOT"/share/labs/*/ | wc -l | tr -d ' ')
    run lab list --plain
    [ "${#lines[@]}" -eq $((builtin + 3)) ]
    [[ "$output" == *"cka-sample/probe-failing"$'\t'"Troubleshooting"* ]] || false
    [[ "$output" == *"cka-sample/service-port"$'\t'"Services & Networking"* ]] || false

    run lab uninstall cka-sample
    [ "$status" -eq 0 ]
    run lab list --plain
    [ "${#lines[@]}" -eq "$builtin" ]
}

@test "pack: install refuses a bad pack and a path that is not a pack" {
    run bash -c "echo y | bash '$KLI_ROOT/libexec/kli-lab' install '$DATA/badpack-name'"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Pack refused"* ]] || false
    run bash -c "echo y | bash '$KLI_ROOT/libexec/kli-lab' install '$BATS_TEST_TMPDIR/nope'"
    [ "$status" -eq 1 ]
    [ ! -d "$KLI_STATE_DIR/lab/packs" ] || [ -z "$(ls "$KLI_STATE_DIR/lab/packs")" ]
}
