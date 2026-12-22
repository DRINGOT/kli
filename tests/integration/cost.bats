#!/usr/bin/env bats
# kli-waste against the kind test cluster (fixtures: overprovisioned, argocd-managed, idle, failed-job).

load ../lib/helpers

setup() {
    setup_kli_env
    WASTE="$KLI_ROOT/libexec/kli-waste"
    PRICES="$KLI_ROOT/tests/unit/data/cost/pricing-test.tsv"
}

# Logs every kubectl invocation to $KCOUNT, then runs the real one.
count_kubectl() {
    local real
    real=$(command -v kubectl)
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/bash\necho "$*" >> "%s"\nexec "%s" "$@"\n' "$BATS_TEST_TMPDIR/kubectl.log" "$real" \
        > "$BATS_TEST_TMPDIR/bin/kubectl"
    chmod +x "$BATS_TEST_TMPDIR/bin/kubectl"
    KCOUNT="$BATS_TEST_TMPDIR/kubectl.log"
    : > "$KCOUNT"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

calls() { wc -l < "$KCOUNT" | tr -d ' '; }

# --- F40 ---
@test "waste --plain: the overprovisioned fixture is the first row" {
    require_kind
    run "$WASTE" waste --plain --samples 1
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE	WORKLOAD	PODS	CPU_REQ_M	CPU_USED_M	CPU_WASTE_M	MEM_REQ_MI	MEM_USED_MI	MEM_WASTE_MI	WASTE_PCT" ]
    [[ "${lines[1]}" == "overprovisioned	deployment/fat	2	1000	"* ]] || false
    IFS=$'\t' read -r _ _ _ _ cpu_used cpu_waste _ mem_used mem_waste pct <<< "${lines[1]}"
    [ "$cpu_used" -lt 50 ]
    [ "$cpu_waste" -gt 950 ]
    [ "$mem_used" -lt 64 ]
    [ "$mem_waste" -gt 960 ]
    [ "$pct" -ge 90 ]
    [[ "$output" != *"kube-system"* ]] || false
}

@test "waste: --all and -n bring kube-system back" {
    require_kind
    run "$WASTE" waste --plain --samples 1 --all
    [[ "$output" == *"kube-system	"* ]] || false
    run "$WASTE" waste --plain --samples 1 -n kube-system
    [ "$status" -eq 0 ]
    [[ "${lines[1]}" == "kube-system	"* ]] || false
    [[ "$output" != *"overprovisioned"* ]] || false
}

@test "waste: 1 x get pods + N x top pods, nothing per pod" {
    require_kind
    count_kubectl
    run "$WASTE" waste --plain --samples 2 --interval 1
    [ "$status" -eq 0 ]
    [ "$(calls)" -eq 3 ]
    [ "$(grep -c '^top pods -A' "$KCOUNT")" -eq 2 ]
    [ "$(grep -c '^get pods -A -o json' "$KCOUNT")" -eq 1 ]
}

@test "waste without jq falls back to custom-columns and still ranks the fixture first" {
    require_kind
    KLI_WASTE_NO_JQ=1 run "$WASTE" waste --plain --samples 1
    [ "$status" -eq 0 ]
    [[ "${lines[1]}" == "overprovisioned	deployment/fat	2	1000	"* ]] || false
}

@test "kli waste goes through the entry point" {
    require_kind
    run "$KLI" waste --plain --samples 1 -n overprovisioned
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 2 ]
    [[ "${lines[1]}" == "overprovisioned	deployment/fat	2	"* ]] || false
}

# --- F41 ---
@test "cost --plain on kind: disclaimer, and n/a because kind nodes have no machine family" {
    require_kind
    run "$WASTE" cost --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "# ESTIMATE ONLY"* ]] || false
    [[ "$output" == *"# pricing: $KLI_ROOT/share/pricing/gke-europe-west4.tsv"* ]] || false
    [[ "$output" == *"# source: https://cloud.google.com/"* ]] || false
    [[ "$output" == *"# retrieved: "* ]] || false
    line=$(printf '%s\n' "$output" | grep '^overprovisioned	deployment/fat	')
    [ "$line" = "overprovisioned	deployment/fat	2	-	no	1000	1024	n/a	n/a	n/a" ]
}

@test "cost with a default-family test table: requests x 730 x price" {
    require_kind
    count_kubectl
    run "$WASTE" cost --plain --pricing "$PRICES"
    [ "$status" -eq 0 ]
    [[ "$output" == *"currency: EUR"* ]] || false
    # 2 x (0.5 vCPU x 1.00 + 0.5 GB x 0.10) x 730
    line=$(printf '%s\n' "$output" | grep '^overprovisioned	deployment/fat	')
    [[ "$line" == "overprovisioned	deployment/fat	2	default	no	1000	1024	803.00	"*"	EUR" ]] || false
    [ "$(calls)" -eq 3 ]
    run "$WASTE" cost --plain --pricing "$PRICES" --by namespace
    [[ "$output" == *"overprovisioned	1	2	1000	1024	803.00	"* ]] || false
}

# --- F42 ---
@test "rightsize --plain: suggestions for the fixtures, ArgoCD app detected" {
    require_kind
    count_kubectl
    run "$WASTE" rightsize --plain --samples 1
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "NAMESPACE	WORKLOAD	CONTAINER	CPU_REQ	CPU_SUGGESTED	"* ]] || false
    # pause containers idle at ~0: floors apply, limits keep their x2 ratio.
    [[ "$output" == *"overprovisioned	deployment/fat	app	500m	10m	512Mi	16Mi	1000m	20m	1024Mi	32Mi	-"* ]] || false
    [[ "$output" == *"argocd-managed	deployment/gitops-app	app	200m	10m	128Mi	16Mi	-	-	-	-	shop"* ]] || false
    [[ "$output" != *"deployment/unmanaged"* ]] || false
    [ "$(calls)" -eq 3 ]
}

@test "rightsize --patch says the fix belongs in Git for the ArgoCD-managed deployment" {
    require_kind
    run "$WASTE" rightsize --patch --samples 1 -n argocd-managed
    [ "$status" -eq 0 ]
    [[ "$output" == *'# ArgoCD: managed by application "shop". A live change would be reverted'* ]] || false
    [[ "$output" == *"GitOps repository"* ]] || false
    [[ "$output" == *"kind: Deployment"* ]] || false
    [[ "$output" == *"name: gitops-app"* ]] || false
    [[ "$output" == *"cpu: 10m  # was 200m"* ]] || false
}

@test "rightsize never changes anything: objects are identical after plain, patch and export" {
    require_kind
    before=$(kubectl get deployments -n overprovisioned -o jsonpath='{range .items[*]}{.metadata.name}={.metadata.resourceVersion}/{.metadata.generation} {end}')
    before_argo=$(kubectl get deployments -n argocd-managed -o jsonpath='{range .items[*]}{.metadata.name}={.metadata.resourceVersion}/{.metadata.generation} {end}')
    count_kubectl
    run "$WASTE" rightsize --plain --samples 1
    [ "$status" -eq 0 ]
    run "$WASTE" rightsize --patch --samples 1
    [ "$status" -eq 0 ]
    run "$WASTE" rightsize --export "$BATS_TEST_TMPDIR/patches" --samples 1
    [ "$status" -eq 0 ]
    [ -s "$BATS_TEST_TMPDIR/patches/overprovisioned-deployment-fat.yaml" ]
    # Only read verbs ever reached kubectl.
    run grep -vE '^(get|top) ' "$KCOUNT"
    [ -z "$output" ]
    after=$(kubectl get deployments -n overprovisioned -o jsonpath='{range .items[*]}{.metadata.name}={.metadata.resourceVersion}/{.metadata.generation} {end}')
    after_argo=$(kubectl get deployments -n argocd-managed -o jsonpath='{range .items[*]}{.metadata.name}={.metadata.resourceVersion}/{.metadata.generation} {end}')
    [ "$before" = "$after" ]
    [ "$before_argo" = "$after_argo" ]
    req=$(kubectl get deployment fat -n overprovisioned -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')
    [ "$req" = "500m" ]
}

# --- F43 ---
@test "idle --plain --days 0: every fixture category is detected" {
    require_kind
    count_kubectl
    run "$WASTE" idle --plain --days 0
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "CATEGORY	NAMESPACE	KIND/NAME	DETAIL" ]
    [[ "$output" == *"pvc-unused	idle	pvc/unused-claim	"* ]] || false
    [[ "$output" == *"lb-no-endpoints	idle	service/lb-nowhere	"* ]] || false
    [[ "$output" == *"deploy-scaled-zero	idle	deployment/parked	replicas=0 for ~"* ]] || false
    [[ "$output" == *"job-no-ttl	failed-job	job/done-no-ttl	"* ]] || false
    [[ "$output" == *"orphan-configmap	idle	configmap/orphan-config	"* ]] || false
    [[ "$output" == *"orphan-secret	idle	secret/orphan-secret	"* ]] || false
    [[ "$output" != *"used-config"* ]] || false
    [[ "$output" != *"kube-root-ca.crt"* ]] || false
    [[ "$output" != *"kube-system"* ]] || false
    # The CronJob-less failed Job is not "completed", and the mounted PVC is in use.
    [[ "$output" != *"job/broken"* ]] || false
    [[ "$output" != *"pvc/data"* ]] || false
    [ "$(calls)" -eq 2 ]
}

@test "idle: a freshly parked deployment is below the default 7 day threshold" {
    require_kind
    run "$WASTE" idle --plain -n idle
    [ "$status" -eq 0 ]
    [[ "$output" != *"deployment/parked"* ]] || false
    [[ "$output" == *"pvc/unused-claim"* ]] || false
    write_config 'idle_days=0'
    run "$WASTE" idle --plain -n idle
    [[ "$output" == *"deployment/parked"* ]] || false
}

@test "idle preview describes the object without printing secret values" {
    require_kind
    run "$WASTE" idle --preview idle secret/orphan-secret
    [ "$status" -eq 0 ]
    [[ "$output" == *"orphan-secret"* ]] || false
    [[ "$output" == *"bytes"* ]] || false
    [[ "$output" != *"dmFsdWU"* ]] || false
}

@test "list mode feeds fzf with namespace and kind/name as the first two fields" {
    require_kind
    run bash -c "'$WASTE' idle --list --days 0 -n idle | sed -E 's/\x1b\[[0-9;]*m//g' | awk '{print \$1, \$2}'"
    [[ "$output" == *"idle deployment/parked"* ]] || false
    run bash -c "'$WASTE' waste --list --samples 1 | sed -E 's/\x1b\[[0-9;]*m//g' | awk 'NR==1{print \$1, \$2}'"
    [ "$output" = "overprovisioned deployment/fat" ]
}
