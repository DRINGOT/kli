#!/usr/bin/env bats
# GKE module against kind (kubectl side) + the gcloud stub (GCP side).
# GKE is simulated with KLI_TEST_CONTEXT=gke_proj_europe-west4_cl: kubectl
# still talks to kind, whose workers carry cloud.google.com/gke-nodepool.

load ../lib/helpers

GKE="$KLI_ROOT/libexec/kli-gke"
T=$'\t'

setup_file() {
    assert_kind_context || return 0
    # Own fixtures only (namespaces gke-wi, gke-gateway, gke-spot). Events
    # expire after the apiserver event TTL, hence the re-apply.
    kubectl apply -f "$KLI_ROOT/tests/fixtures/gke-wi.yaml" \
        -f "$KLI_ROOT/tests/fixtures/gke-gateway.yaml" \
        -f "$KLI_ROOT/tests/fixtures/gke-spot.yaml" >/dev/null
    "$KLI_ROOT/tests/fixtures/gke-status.sh" >/dev/null
    kubectl -n gke-gateway rollout status deployment/web --timeout=120s >/dev/null
    kubectl -n gke-wi wait --for=condition=Ready pod/wi-ok pod/wi-noannot --timeout=120s >/dev/null
}

setup() {
    setup_kli_env
    unset GCLOUD_STUB_SCENARIO GCLOUD_STUB_NO_AUTH KLI_NO_CACHE KLI_GKE_NO_JQ
}

gke_ctx() {
    use_gcloud_stub
    export KLI_TEST_CONTEXT="gke_proj_europe-west4_cl"
}

# Nothing the module does may reach a mutating gcloud verb.
assert_gcloud_read_only() {
    ! grep -Eq ' (get-credentials|create|delete|update|add-iam-policy-binding|remove-iam-policy-binding|set-iam-policy|resize|upgrade|enable|annotate) ' "$GCLOUD_STUB_LOG" || false
}

# --- F30 ---

@test "F30 plain kind context: labeled nodes alone do not enable GKE (gcloud unauthenticated)" {
    require_kind
    use_gcloud_stub
    export GCLOUD_STUB_NO_AUTH=1
    run "$GKE" detect --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gke=no"* ]] || false
    [[ "$output" == *"source=node-label"* ]] || false
    [[ "$output" == *"gcloud=unauthenticated"* ]] || false
    load_kli_lib
    ! kli_gke_enabled || false
    run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "$output" = "GKE module disabled: gcloud has no active account (run: gcloud auth login)" ]
}

@test "F30 plain kind context: KLI_GKE=off hides the module even with a working gcloud" {
    require_kind
    use_gcloud_stub
    export KLI_GKE=off
    load_kli_lib
    ! kli_gke_enabled || false
    run "$GKE" detect --plain
    [[ "$output" == *"gke=no"* ]] || false
    [[ "$output" == *"reason=disabled by KLI_GKE=off"* ]] || false
}

@test "F30 node-label detection: on, but coordinates must come from the config" {
    require_kind
    use_gcloud_stub
    run "$GKE" detect --plain
    [[ "$output" == *"gke=yes"* ]] || false
    [[ "$output" == *"source=node-label"* ]] || false
    [[ "$output" == *"project="$'\n'* ]] || false
    run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"cannot tell project/location/cluster"* ]] || false
    write_config "gke_project=proj" "gke_location=europe-west4" "gke_cluster=cl"
    run "$GKE" pools --plain
    [[ "$output" == *"pool-a${T}e2-standard-4"* ]] || false
}

# --- F32 ---

@test "F32 pools --plain: gcloud pool config joined with live kubectl usage" {
    require_kind
    gke_ctx
    run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "POOL${T}MACHINE${T}SPOT${T}AUTOSCALE${T}NODES${T}ZONES${T}VERSION${T}UPGRADE${T}STATUS${T}CPU${T}CPU%${T}MEM${T}MEM%" ]
    [[ "${lines[1]}" =~ ^pool-a${T}e2-standard-4${T}no${T}1-5/zone${T}1${T}europe-west4-a,europe-west4-b${T}1\.31\.4-gke\.1183000${T}surge=1,unavail=0${T}RUNNING${T}[0-9]+m${T}[0-9]+%${T}[0-9]+Mi${T}[0-9]+%$ ]] || false
    [[ "${lines[2]}" =~ ^pool-b${T}n2-standard-8${T}spot${T}0-3/total${T}1${T}europe-west4-a${T}1\.30\.8-gke\.1162000${T}surge=2,unavail=1${T}RUNNING${T}[0-9]+m${T}[0-9]+%${T}[0-9]+Mi${T}[0-9]+%$ ]] || false
    [ "${#lines[@]}" -eq 3 ]
    assert_gcloud_read_only
}

@test "F32 pools: the cluster description is cached between runs" {
    require_kind
    gke_ctx
    "$GKE" pools --plain >/dev/null
    "$GKE" pools --plain >/dev/null
    [ "$(grep -c 'container clusters describe cl --location=europe-west4 --project=proj --format=json' "$GCLOUD_STUB_LOG")" -eq 1 ]
}

@test "F32 pools: unknown cluster gives one clear line" {
    require_kind
    use_gcloud_stub
    export KLI_TEST_CONTEXT="gke_proj_europe-west4_nope"
    run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == "GKE: could not read cluster proj/europe-west4/nope"* ]] || false
}

@test "F32 pools: jq missing gives one clear line" {
    require_kind
    gke_ctx
    KLI_GKE_NO_JQ=1 run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "$output" = "jq is required for the node pools view" ]
}

# --- F34 ---

@test "F34 wi: passing chain" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=wi-pass
    run "$GKE" wi wi-ok -n gke-wi --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "HOP${T}STATUS${T}DETAIL" ]
    [[ "${lines[1]}" == "pod${T}ok${T}gke-wi/wi-ok ksa=wi-ksa node=kli-test-worker" ]] || false
    [ "${lines[2]}" = "ksa-annotation${T}ok${T}app-gsa@proj.iam.gserviceaccount.com" ]
    [ "${lines[3]}" = "cluster-wi${T}ok${T}workload pool proj.svc.id.goog" ]
    [ "${lines[4]}" = "gsa-exists${T}ok${T}app-gsa@proj.iam.gserviceaccount.com" ]
    [ "${lines[5]}" = "iam-binding${T}ok${T}roles/iam.workloadIdentityUser granted to serviceAccount:proj.svc.id.goog[gke-wi/wi-ksa]" ]
    [ "${lines[6]}" = "node-metadata${T}ok${T}node pool pool-a runs the GKE metadata server" ]
    [ "${lines[7]}" = "result${T}pass${T}all hops are valid" ]
    [[ "$output" != *"fix${T}"* ]] || false
    assert_gcloud_read_only
}

@test "F34 wi: failing chain prints a fix per broken hop, and runs none" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=wi-fail
    run "$GKE" wi wi-ok -n gke-wi --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gsa-exists${T}ok${T}"* ]] || false
    [[ "$output" == *"iam-binding${T}fail${T}roles/iam.workloadIdentityUser is not granted to serviceAccount:proj.svc.id.goog[gke-wi/wi-ksa]"* ]] || false
    [[ "$output" == *"fix${T}iam-binding${T}gcloud iam service-accounts add-iam-policy-binding app-gsa@proj.iam.gserviceaccount.com --project=proj --role=roles/iam.workloadIdentityUser '--member=serviceAccount:proj.svc.id.goog[gke-wi/wi-ksa]'"* ]] || false
    [[ "$output" == *"node-metadata${T}fail${T}node pool pool-a has workloadMetadataConfig.mode=GCE_METADATA (need GKE_METADATA)"* ]] || false
    [[ "$output" == *"fix${T}node-metadata${T}gcloud container node-pools update pool-a --cluster=cl --location=europe-west4 --project=proj --workload-metadata=GKE_METADATA"* ]] || false
    [[ "$output" == *"result${T}fail${T}2 hop(s) failed"* ]] || false
    assert_gcloud_read_only
}

@test "F34 wi: KSA without annotation fails at the second hop, GSA hops are skipped" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=wi-pass
    run "$GKE" wi wi-noannot -n gke-wi --plain
    [[ "$output" == *"pod${T}ok${T}gke-wi/wi-noannot ksa=plain-ksa"* ]] || false
    [[ "$output" == *"ksa-annotation${T}fail${T}ServiceAccount gke-wi/plain-ksa has no iam.gke.io/gcp-service-account annotation"* ]] || false
    [[ "$output" == *"fix${T}ksa-annotation${T}kubectl annotate serviceaccount plain-ksa -n gke-wi iam.gke.io/gcp-service-account=GSA_NAME@proj.iam.gserviceaccount.com"* ]] || false
    [[ "$output" == *"gsa-exists${T}skip${T}"* ]] || false
    [[ "$output" == *"iam-binding${T}skip${T}"* ]] || false
    [[ "$output" == *"result${T}fail${T}1 hop(s) failed"* ]] || false
    ! grep -q "service-accounts" "$GCLOUD_STUB_LOG" || false
    # The annotation is still absent: the fix was only printed.
    [ -z "$(kubectl get sa plain-ksa -n gke-wi -o 'jsonpath={.metadata.annotations.iam\.gke\.io/gcp-service-account}')" ]
}

@test "F34 wi: GSA that does not exist" {
    require_kind
    gke_ctx
    run "$GKE" wi wi-ok -n gke-wi --plain
    [[ "$output" == *"gsa-exists${T}fail${T}app-gsa@proj.iam.gserviceaccount.com not found in project proj"* ]] || false
    [[ "$output" == *"fix${T}gsa-exists${T}gcloud iam service-accounts create app-gsa --project=proj"* ]] || false
    [[ "$output" == *"iam-binding${T}skip${T}"* ]] || false
    assert_gcloud_read_only
}

@test "F34 wi: a GSA that cannot be read is unknown, never 'create it'" {
    require_kind
    gke_ctx
    GCLOUD_STUB_IAM_DENIED=1 run "$GKE" wi wi-ok -n gke-wi --plain
    [[ "$output" == *"gsa-exists${T}unknown${T}cannot read app-gsa@proj.iam.gserviceaccount.com"* ]] || false
    [[ "$output" != *"service-accounts create"* ]] || false
    assert_gcloud_read_only
}

@test "F34 wi: unknown pod" {
    require_kind
    gke_ctx
    run "$GKE" wi nope -n gke-wi --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"pod${T}fail${T}pod gke-wi/nope not found"* ]] || false
    [[ "$output" == *"result${T}fail"* ]] || false
}

@test "F34 wi --plain without a pod: pods with their KSA and GSA annotation" {
    require_kind
    gke_ctx
    run "$GKE" wi -n gke-wi --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE${T}POD${T}KSA${T}GSA" ]
    [[ "$output" == *"gke-wi${T}wi-ok${T}wi-ksa${T}app-gsa@proj.iam.gserviceaccount.com"* ]] || false
    [[ "$output" == *"gke-wi${T}wi-noannot${T}plain-ksa${T}-"* ]] || false
}

@test "F34 wi --show (fzf preview path): check marks" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=wi-fail
    run "$GKE" wi --show wi-ok -n gke-wi
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"✅ pod"* ]] || false
    [[ "$out" == *"❌ iam-binding"* ]] || false
    [[ "$out" == *"fix: gcloud iam service-accounts add-iam-policy-binding"* ]] || false
}

# --- F35 ---

@test "F35 gateway --plain: conditions, backends, NEG, LB health and diagnosis" {
    require_kind
    gke_ctx
    run "$GKE" gateway -n gke-gateway --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "KIND${T}NAMESPACE${T}NAME${T}STATUS${T}DETAIL" ]
    [[ "$output" == *"gateway${T}gke-gateway${T}web-gw${T}Accepted=True Programmed=True${T}class=kli-test-gke-l7 addresses=203.0.113.10 listeners=1"* ]] || false
    [[ "$output" == *"gateway${T}gke-gateway${T}stuck-gw${T}Accepted=True Programmed=False(Invalid)"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}stuck-gw${T}gateway-not-programmed"* ]] || false
    [[ "$output" == *"httproute${T}gke-gateway${T}web-route${T}Accepted=True ResolvedRefs=True${T}parents=web-gw backends=web-svc:80"* ]] || false
    [[ "$output" == *"httproute${T}gke-gateway${T}broken-route${T}Accepted=True ResolvedRefs=False(BackendNotFound)"* ]] || false
    [[ "$output" == *"backend${T}gke-gateway${T}web-svc:80${T}endpoints=1 neg=k8s1-1a2b3c4d-gke-gateway-web-svc-80-5e6f7a8b${T}zones=europe-west4-a,europe-west4-b hcp=none"* ]] || false
    [[ "$output" == *"health${T}gke-gateway${T}web-svc:80${T}HEALTHY=1 UNHEALTHY=0${T}backend-service=gkegw1-ab12-gke-gateway-web-svc-80-zx9y8w7v6u5t scope=global"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}dead-svc:80${T}no-ready-endpoints"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}noneg-svc:80${T}no-neg"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}missing-svc:80${T}service-not-found"* ]] || false
    # The healthy backend gets no diagnosis.
    [[ "$output" != *"diagnosis${T}gke-gateway${T}web-svc:80"* ]] || false
    grep -q "compute backend-services get-health gkegw1-ab12-gke-gateway-web-svc-80-zx9y8w7v6u5t --global --project=proj --format=json" "$GCLOUD_STUB_LOG"
    grep -q "compute backend-services get-health gkegw1-ab12-gke-gateway-dead-svc-80-aa11bb22cc33 --region=europe-west4 --project=proj --format=json" "$GCLOUD_STUB_LOG"
    assert_gcloud_read_only
}

@test "F35 gateway: Ready pods but unhealthy for the LB explains the health check mismatch" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=gw-unhealthy
    run "$GKE" gateway -n gke-gateway --plain
    [[ "$output" == *"health${T}gke-gateway${T}web-svc:80${T}HEALTHY=0 UNHEALTHY=1"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}web-svc:80${T}health-check-mismatch${T}1 endpoint(s) Ready in Kubernetes but none healthy for the LB"* ]] || false
    [[ "$output" == *"no HealthCheckPolicy"*"readinessProbe: /healthz:8080"* ]] || false
}

@test "F35 gateway: all namespaces by default, HealthCheckPolicy CRD absence is silent" {
    require_kind
    gke_ctx
    run "$GKE" gateway --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gateway${T}gke-gateway${T}web-gw"* ]] || false
    [[ "$output" != *"healthcheckpolic"* ]] || false
    [[ "$output" != *"Error from server"* ]] || false
    [[ "$output" != *"doesn't have a resource type"* ]] || false
}

@test "F35 gateway: namespace without Gateway objects prints the header only" {
    require_kind
    gke_ctx
    run "$GKE" gateway -n gke-wi --plain
    [ "$status" -eq 0 ]
    [ "$output" = "KIND${T}NAMESPACE${T}NAME${T}STATUS${T}DETAIL" ]
}

@test "F35 gateway without jq: conditions only, with a one-line notice" {
    require_kind
    gke_ctx
    KLI_GKE_NO_JQ=1 run "$GKE" gateway -n gke-gateway --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gateway${T}gke-gateway${T}web-gw${T}Accepted=True Programmed=True${T}class=kli-test-gke-l7"* ]] || false
    [[ "$output" == *"httproute${T}gke-gateway${T}broken-route${T}Accepted=True ResolvedRefs=False${T}backends=missing-svc"* ]] || false
    [[ "$output" == *"# jq is required for backend, NEG and health analysis"* ]] || false
}

@test "F35 gateway --list (fzf reload path) is aligned and free of raw tabs" {
    require_kind
    gke_ctx
    run "$GKE" gateway -n gke-gateway --list
    [ "$status" -eq 0 ]
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" != *"$T"* ]] || false
    [[ "$(printf '%s\n' "$out" | head -n 1)" =~ ^KIND\ +NAMESPACE\ +NAME\ +STATUS\ +DETAIL$ ]] || false
    [[ "$out" == *"gateway    gke-gateway  web-gw"* ]] || false
}

# --- F37 ---

@test "F37 spot --plain: node events from kind merged with gcloud preemptions" {
    require_kind
    gke_ctx
    run "$GKE" spot --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "TIME${T}SOURCE${T}NODE${T}REASON${T}WORKLOADS" ]
    [[ "$output" == *"2026-01-01T10:02:00Z${T}event${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}RemovingNode${T}gke-spot/checkout,gke-spot/queue"* ]] || false
    [[ "$output" == *"2026-01-01T10:00:00Z${T}event${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}Shutdown${T}gke-spot/checkout,gke-spot/queue"* ]] || false
    [[ "$output" == *"2026-01-01T10:01:58Z${T}gcloud${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}preempted${T}gke-spot/checkout,gke-spot/queue"* ]] || false
    [[ "$output" == *"2025-12-31T10:02:00Z${T}gcloud${T}gke-cl-pool-b-1a2b3c4d-old1${T}preempted${T}-"* ]] || false
    [[ "$output" != *"NodeReady"* ]] || false
    grep -q "compute operations list --filter=operationType=compute.instances.preempted --sort-by=~insertTime --limit=200 --project=proj --format=json" "$GCLOUD_STUB_LOG"
    assert_gcloud_read_only
}

@test "F37 spot: no gcloud preemption still shows the node events" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=empty
    run "$GKE" spot --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"${T}event${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}Shutdown${T}"* ]] || false
    [[ "$output" != *"${T}gcloud${T}"* ]] || false
}

# --- F38 ---

@test "F38 upgrade --plain: gcloud versions plus the live deprecated-API metric" {
    require_kind
    gke_ctx
    run "$GKE" upgrade --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "SECTION${T}NAME${T}VALUE" ]
    [[ "$output" == *"cluster${T}channel${T}REGULAR"* ]] || false
    [[ "$output" == *"cluster${T}control-plane${T}1.31.4-gke.1183000"* ]] || false
    [[ "$output" == *"nodepool${T}pool-b${T}1.30.8-gke.1162000 (1 minor behind the control plane)"* ]] || false
    [[ "$output" == *"upgrade${T}available${T}1.32.1-gke.1200000,1.31.5-gke.1023000"* ]] || false
    # kind serves /metrics: the section is either a list or an explicit "none".
    [[ "$output" == *"deprecated-api${T}"* ]] || false
    [[ "$output" != *"deprecated-api${T}unavailable"* ]] || false
    [[ "$output" == *"insight${T}DEPRECATION_K8S_1_32_FLOWCONTROL_V1BETA3${T}"* ]] || false
    grep -q "container get-server-config --location=europe-west4 --project=proj --format=json" "$GCLOUD_STUB_LOG"
    assert_gcloud_read_only
}

@test "F38 deprecated-API parser agrees with the raw kind metrics" {
    require_kind
    KLI_SOURCE_ONLY=1 source "$GKE"
    raw=$(kubectl get --raw /metrics)
    expected=$(printf '%s\n' "$raw" | grep -c '^apiserver_requested_deprecated_apis{.* 1$' || true)
    got=$(printf '%s\n' "$raw" | gke_deprecated_apis | grep -c . || true)
    [ "$got" -eq "$expected" ]
}

# --- F39 ---

@test "F39 ips --plain: capacity per pool from gcloud, nodes and pods from kind" {
    require_kind
    gke_ctx
    run "$GKE" ips --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# network=shared-net subnet=shared-subnet host_project=host-proj shared_vpc=yes" ]
    [[ "${lines[1]}" == "# cluster_pod_range=pods-main cluster_pod_cidr=10.8.0.0/20 services_range=services"* ]] || false
    [ "${lines[2]}" = "POOL${T}RANGE${T}CIDR${T}NODE_CIDR${T}MAX_NODES${T}NODES${T}RANGE_NODES${T}USED%${T}PODS${T}POD_CAP${T}STATUS" ]
    [[ "${lines[3]}" =~ ^pool-a${T}pods-main${T}10\.8\.0\.0/20${T}/24${T}16${T}1${T}1${T}6%${T}[0-9]+${T}110${T}ok$ ]] || false
    [[ "${lines[4]}" =~ ^pool-b${T}pods-small${T}10\.12\.0\.0/25${T}/26${T}2${T}1${T}1${T}50%${T}[0-9]+${T}32${T}ok$ ]] || false
    assert_gcloud_read_only
}

@test "F39 ips: a full range is flagged" {
    require_kind
    gke_ctx
    export GCLOUD_STUB_SCENARIO=ips-full
    run "$GKE" ips --plain
    [[ "${lines[4]}" =~ ^pool-b${T}pods-small${T}10\.12\.0\.0/26${T}/26${T}1${T}1${T}1${T}100%${T}[0-9]+${T}32${T}WARN$ ]] || false
    [[ "${lines[3]}" == *"${T}ok" ]] || false
}
