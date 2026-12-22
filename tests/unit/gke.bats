#!/usr/bin/env bats
# GKE module: pure functions, parsers on captured JSON, and the gcloud-only
# paths through the stub (no cluster needed: KLI_TEST_CONTEXT names a GKE
# context, so detection never asks kubectl).

load ../lib/helpers

DATA="$KLI_ROOT/tests/unit/data/gke"
FIX="$KLI_ROOT/tests/stubs/gcloud-fixtures"
GKE="$KLI_ROOT/libexec/kli-gke"
T=$'\t'

setup() {
    setup_kli_env
    unset GCLOUD_STUB_SCENARIO GCLOUD_STUB_NO_AUTH KLI_NO_CACHE KLI_GKE_NO_JQ
}

load_gke() {
    KLI_SOURCE_ONLY=1 source "$GKE"
}

gke_ctx() {
    use_gcloud_stub
    export KLI_TEST_CONTEXT="gke_proj_europe-west4_cl"
}

# --- F30: detection ---

@test "F30 parse_context: project/location/cluster from a gke_ context name" {
    load_kli_lib
    kli_gke_parse_context "gke_proj_europe-west4_cl"
    [ "$KLI_GKE_PROJECT" = "proj" ]
    [ "$KLI_GKE_LOCATION" = "europe-west4" ]
    [ "$KLI_GKE_CLUSTER" = "cl" ]
}

@test "F30 parse_context: zonal location and cluster names with underscores-free dashes" {
    load_kli_lib
    kli_gke_parse_context "gke_my-proj-123_us-central1-a_prod-eu-1"
    [ "$KLI_GKE_PROJECT" = "my-proj-123" ]
    [ "$KLI_GKE_LOCATION" = "us-central1-a" ]
    [ "$KLI_GKE_CLUSTER" = "prod-eu-1" ]
}

@test "F30 parse_context: non-GKE name fails and leaves the fields empty" {
    load_kli_lib
    run kli_gke_parse_context "kind-kli-test"
    [ "$status" -ne 0 ]
    kli_gke_parse_context "kind-kli-test" || true
    [ -z "$KLI_GKE_PROJECT$KLI_GKE_LOCATION$KLI_GKE_CLUSTER" ]
}

@test "F30 parse_context: config overrides win, and complete a non-GKE name" {
    write_config "gke_project=other" "gke_location=europe-west1" "gke_cluster=renamed"
    load_kli_lib
    kli_gke_parse_context "gke_proj_europe-west4_cl"
    [ "$KLI_GKE_PROJECT" = "other" ]
    [ "$KLI_GKE_LOCATION" = "europe-west1" ]
    [ "$KLI_GKE_CLUSTER" = "renamed" ]
    kli_gke_parse_context "some-renamed-context"
    [ "$KLI_GKE_CLUSTER" = "renamed" ]
}

@test "F30 detect_reason: every disabling condition has its own message" {
    load_gke
    run gke_detect_reason off context-name ready ctx
    [ "$status" -eq 1 ]; [[ "$output" == *"KLI_GKE=off"* ]]
    run gke_detect_reason "" none ready kind-x
    [ "$status" -eq 1 ]; [[ "$output" == *"kind-x is not a GKE cluster"* ]]
    run gke_detect_reason "" context-name missing ctx
    [ "$status" -eq 1 ]; [[ "$output" == *"not installed"* ]]
    run gke_detect_reason "" node-label unauthenticated ctx
    [ "$status" -eq 1 ]; [[ "$output" == *"no active account"* ]]
    run gke_detect_reason "" node-label ready ctx
    [ "$status" -eq 0 ]; [[ "$output" == *"via node-label"* ]]
}

@test "F30 kli_gke_enabled: on with a gke_ context and an authenticated gcloud" {
    gke_ctx
    load_kli_lib
    kli_gke_enabled
}

@test "F30 kli_gke_enabled: off when gcloud has no active account" {
    gke_ctx
    export GCLOUD_STUB_NO_AUTH=1
    load_kli_lib
    ! kli_gke_enabled || false
}

@test "F30 kli_gke_enabled: off with KLI_GKE=off" {
    gke_ctx
    export KLI_GKE=off
    load_kli_lib
    ! kli_gke_enabled || false
}

@test "F30 detect --plain: gke=yes with parsed coordinates" {
    gke_ctx
    run "$GKE" detect --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gke=yes"* ]] || false
    [[ "$output" == *"source=context-name"* ]] || false
    [[ "$output" == *"gcloud=ready"* ]] || false
    [[ "$output" == *"project=proj"* ]] || false
    [[ "$output" == *"location=europe-west4"* ]] || false
    [[ "$output" == *"cluster=cl"* ]] || false
}

@test "F30 detect --plain: unauthenticated gcloud turns the module off" {
    gke_ctx
    export GCLOUD_STUB_NO_AUTH=1
    run "$GKE" detect --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gke=no"* ]] || false
    [[ "$output" == *"gcloud=unauthenticated"* ]] || false
    [[ "$output" == *"reason=gcloud has no active account"* ]] || false
}

@test "F30 detect --plain: gcloud missing from PATH" {
    export KLI_TEST_CONTEXT="gke_proj_europe-west4_cl"
    # A PATH with the basics but no gcloud at all.
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    for b in bash readlink dirname cat sed awk tr date stat mkdir rm mv printf sleep sort column grep head wc cut mktemp env; do
        p=$(command -v "$b") && ln -sf "$p" "$BATS_TEST_TMPDIR/bin/$b"
    done
    PATH="$BATS_TEST_TMPDIR/bin" run "$BATS_TEST_TMPDIR/bin/bash" "$GKE" detect --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"gke=no"* ]] || false
    [[ "$output" == *"gcloud=missing"* ]] || false
}

@test "F30 every gcloud-backed sub prints one line and exits 0 when the module is off" {
    gke_ctx
    export GCLOUD_STUB_NO_AUTH=1
    for sub in clusters pools wi gateway logs spot upgrade ips; do
        run "$GKE" "$sub" --plain
        [ "$status" -eq 0 ]
        [ "${#lines[@]}" -eq 1 ]
        [[ "$output" == "GKE module disabled: gcloud has no active account"* ]] || false
    done
}

@test "F30 KLI_GKE=off disables every sub" {
    gke_ctx
    KLI_GKE=off run "$GKE" pools --plain
    [ "$status" -eq 0 ]
    [ "$output" = "GKE module disabled: disabled by KLI_GKE=off" ]
}

@test "no sub, not a TTY: lists the subcommands; unknown sub is an error" {
    run "$GKE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"clusters"* && "$output" == *"ips"* ]]
    run "$GKE" bogus
    [ "$status" -eq 2 ]
}

# --- helpers ---

@test "timeout helper: kills a slow command and returns 124" {
    load_gke
    start=$(date +%s)
    run gke_timeout 1 sleep 10
    end=$(date +%s)
    [ "$status" -eq 124 ]
    [ $((end - start)) -lt 5 ]
}

@test "timeout helper: passes output and exit code through, without waiting" {
    load_gke
    start=$(date +%s)
    out=$(gke_timeout 30 echo hello)
    end=$(date +%s)
    [ "$out" = "hello" ]
    [ $((end - start)) -lt 5 ]
    run gke_timeout 30 sh -c 'exit 7'
    [ "$status" -eq 7 ]
}

@test "gke_gcloud: slow gcloud is cut at gcloud_timeout" {
    mkdir -p "$BATS_TEST_TMPDIR/slow"
    printf '#!/bin/sh\nsleep 10\necho "[]"\n' > "$BATS_TEST_TMPDIR/slow/gcloud"
    chmod +x "$BATS_TEST_TMPDIR/slow/gcloud"
    write_config "gcloud_timeout=1"
    PATH="$BATS_TEST_TMPDIR/slow:$PATH"
    load_gke
    start=$(date +%s)
    run gke_gcloud projects list
    end=$(date +%s)
    [ "$status" -eq 124 ]
    [ -z "$output" ]
    [ $((end - start)) -lt 5 ]
}

@test "urlencode: reserved characters, spaces, quotes" {
    load_gke
    [ "$(gke_urlencode 'a-b_c.d~e')" = "a-b_c.d~e" ]
    [ "$(gke_urlencode 'k="v" AND x/y;z?&#')" = "k%3D%22v%22%20AND%20x%2Fy%3Bz%3F%26%23" ]
    [ "$(gke_urlencode 'ns[a/b]:1+2')" = "ns%5Ba%2Fb%5D%3A1%2B2" ]
}

# --- F31: clusters ---

@test "F31 projects parser: active projects only, Apps Script projects skipped" {
    load_gke
    run gke_projects_parse < "$FIX/projects-list.json"
    [ "$output" = "proj"$'\n'"proj-staging"$'\n'"proj-noapi" ]
    out=$(echo '[{"projectId":"sys-12345678901234567890","lifecycleState":"ACTIVE"},{"projectId":"real"}]' | gke_projects_parse)
    [ "$out" = "real" ]
}

@test "F31 clusters parser: zonal, regional, autopilot, missing channel" {
    load_gke
    run gke_clusters_parse proj < "$FIX/container-clusters-list.proj.json"
    [ "${lines[0]}" = "proj${T}europe-west4${T}cl${T}RUNNING${T}1.31.4-gke.1183000${T}2${T}REGULAR${T}standard" ]
    [ "${lines[1]}" = "proj${T}europe-west1-b${T}batch${T}RUNNING${T}1.30.8-gke.1162000${T}6${T}-${T}standard" ]
    run gke_clusters_parse proj-staging < "$FIX/container-clusters-list.proj-staging.json"
    [[ "$output" == *"staging-auto${T}RECONCILING"* ]] || false
    [[ "$output" == *"RAPID${T}autopilot" ]] || false
}

@test "F31 get-credentials command: --location for regional and zonal" {
    load_gke
    gke_credentials_cmd cl europe-west4 proj
    [ "$(kli_cmdline "${GKE_CMD[@]}")" = "gcloud container clusters get-credentials cl --location=europe-west4 --project=proj" ]
    gke_credentials_cmd batch europe-west1-b proj
    [ "$(kli_cmdline "${GKE_CMD[@]}")" = "gcloud container clusters get-credentials batch --location=europe-west1-b --project=proj" ]
}

@test "F31 clusters --plain: lists every project in order, skips failing ones" {
    gke_ctx
    run "$GKE" clusters --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "PROJECT${T}LOCATION${T}NAME${T}STATUS${T}VERSION${T}NODES${T}CHANNEL${T}MODE" ]
    [[ "${lines[1]}" == "proj${T}europe-west4${T}cl${T}"* ]] || false
    [[ "${lines[2]}" == "proj${T}europe-west1-b${T}batch${T}"* ]] || false
    [[ "${lines[3]}" == "proj-staging${T}europe-west1${T}staging-auto${T}"* ]] || false
    [ "${#lines[@]}" -eq 4 ]
    grep -q "container clusters list --project=proj-noapi --format=json" "$GCLOUD_STUB_LOG"
    ! grep -q "proj-deleted" "$GCLOUD_STUB_LOG" || false
}

@test "F31 clusters works without a GKE context (gcloud is enough)" {
    use_gcloud_stub
    export KLI_TEST_CONTEXT="kind-somewhere"
    run "$GKE" clusters --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"staging-auto"* ]] || false
}

@test "F31 clusters list is cached: second run makes no gcloud list call" {
    gke_ctx
    "$GKE" clusters --plain >/dev/null
    : > "$GCLOUD_STUB_LOG"
    run "$GKE" clusters --plain
    [[ "$output" == *"staging-auto"* ]] || false
    ! grep -q "clusters list" "$GCLOUD_STUB_LOG" || false
    ! grep -q "projects list" "$GCLOUD_STUB_LOG" || false
}

@test "F31 concurrency limit of 1 still lists everything" {
    gke_ctx
    KLI_GKE_PARALLEL=1 run "$GKE" clusters --plain
    [ "${#lines[@]}" -eq 4 ]
}

@test "F31 --print-command resolves project and location from the list" {
    gke_ctx
    run "$GKE" clusters --print-command staging-auto
    [ "$status" -eq 0 ]
    [ "$output" = "gcloud container clusters get-credentials staging-auto --location=europe-west1 --project=proj-staging" ]
    run "$GKE" clusters --print-command batch
    [ "$output" = "gcloud container clusters get-credentials batch --location=europe-west1-b --project=proj" ]
    run "$GKE" clusters --print-command nope
    [ "$status" -eq 1 ]
    ! grep -q "get-credentials" "$GCLOUD_STUB_LOG" || false
}

@test "F31 --connect asks first: 'n' never calls get-credentials" {
    gke_ctx
    run bash -c "echo n | '$GKE' clusters --connect cl"
    [ "$status" -eq 0 ]
    [[ "$output" == *"get-credentials cl --location=europe-west4 --project=proj"* ]] || false
    [[ "$output" == *"Cancelled"* ]] || false
    ! grep -q "get-credentials" "$GCLOUD_STUB_LOG" || false
    [ ! -s "$KLI_STATE_DIR/audit.log" ]
}

# --- F32: pools ---

@test "F32 pools parser: spot, autoscaling per zone vs total, upgrade settings" {
    load_gke
    run gke_pools_parse "$FIX/container-clusters-describe--cl.json"
    [ "${lines[0]}" = "pool-a${T}e2-standard-4${T}no${T}1-5/zone${T}europe-west4-a,europe-west4-b${T}1.31.4-gke.1183000${T}surge=1,unavail=0${T}RUNNING" ]
    [ "${lines[1]}" = "pool-b${T}n2-standard-8${T}spot${T}0-3/total${T}europe-west4-a${T}1.30.8-gke.1162000${T}surge=2,unavail=1${T}RUNNING" ]
}

@test "F32 pools parser: preemptible, no autoscaling, blue-green, missing fields" {
    load_gke
    echo '{"nodePools":[{"name":"old","config":{"preemptible":true},"upgradeSettings":{"strategy":"BLUE_GREEN"}},{"name":"bare"}]}' > "$BATS_TEST_TMPDIR/c.json"
    run gke_pools_parse "$BATS_TEST_TMPDIR/c.json"
    [ "${lines[0]}" = "old${T}-${T}preemptible${T}off${T}-${T}-${T}blue-green${T}-" ]
    [ "${lines[1]}" = "bare${T}-${T}no${T}off${T}-${T}-${T}-${T}-" ]
}

@test "F32 pool usage: sums per pool label, percent of allocatable" {
    load_gke
    run gke_pool_usage "$DATA/nodes.txt" "$DATA/top.txt"
    # pool-a: 2 nodes, 2940m of 7840m = 37%, 9300Mi of ~24802Mi = 37%
    [ "${lines[0]}" = "pool-a${T}2${T}2940m${T}37%${T}9300Mi${T}37%" ]
    # pool-b: 4000m of 8000m, 15Gi of 30Gi
    [ "${lines[1]}" = "pool-b${T}1${T}4000m${T}50%${T}15360Mi${T}50%" ]
    # metrics unknown for the only node: counted, usage "-"
    [ "${lines[2]}" = "pool-c${T}1${T}-${T}-${T}-${T}-" ]
    [ "${#lines[@]}" -eq 3 ]
}

@test "F32 pools join: gcloud pools keep their order, kubectl-only pools are flagged" {
    load_gke
    gke_pools_parse "$FIX/container-clusters-describe--cl.json" > "$BATS_TEST_TMPDIR/pools"
    gke_pool_usage "$DATA/nodes.txt" "$DATA/top.txt" > "$BATS_TEST_TMPDIR/usage"
    run gke_pools_join "$BATS_TEST_TMPDIR/pools" "$BATS_TEST_TMPDIR/usage"
    [ "${lines[0]}" = "pool-a${T}e2-standard-4${T}no${T}1-5/zone${T}2${T}europe-west4-a,europe-west4-b${T}1.31.4-gke.1183000${T}surge=1,unavail=0${T}RUNNING${T}2940m${T}37%${T}9300Mi${T}37%" ]
    [[ "${lines[1]}" == "pool-b${T}n2-standard-8${T}spot${T}0-3/total${T}1${T}"* ]] || false
    [ "${lines[2]}" = "pool-c${T}-${T}-${T}-${T}1${T}-${T}-${T}-${T}not-in-gcloud${T}-${T}-${T}-${T}-" ]
}

@test "F32 pools join: a pool without nodes shows 0 nodes" {
    load_gke
    gke_pools_parse "$FIX/container-clusters-describe--cl.json" > "$BATS_TEST_TMPDIR/pools"
    : > "$BATS_TEST_TMPDIR/usage"
    run gke_pools_join "$BATS_TEST_TMPDIR/pools" "$BATS_TEST_TMPDIR/usage"
    [[ "${lines[0]}" == "pool-a${T}e2-standard-4${T}no${T}1-5/zone${T}0${T}"* ]] || false
    [[ "${lines[0]}" == *"RUNNING${T}-${T}-${T}-${T}-" ]] || false
}

# --- F34: workload identity ---

@test "F34 member string and GSA project" {
    load_gke
    [ "$(gke_wi_member proj.svc.id.goog shop checkout)" = "serviceAccount:proj.svc.id.goog[shop/checkout]" ]
    [ "$(gke_gsa_project app-gsa@other-proj.iam.gserviceaccount.com)" = "other-proj" ]
    run gke_gsa_project "someone@example.com"
    [ "$status" -ne 0 ]
    run gke_gsa_project "123456-compute@developer.gserviceaccount.com"
    [ "$status" -ne 0 ]
}

@test "F34 IAM binding check: exact member under roles/iam.workloadIdentityUser only" {
    load_gke
    gsa="app-gsa@proj.iam.gserviceaccount.com"
    gke_wi_has_binding 'serviceAccount:proj.svc.id.goog[gke-wi/wi-ksa]' < "$FIX/wi-pass/iam-service-accounts-get-iam-policy--$gsa.json"
    ! gke_wi_has_binding 'serviceAccount:proj.svc.id.goog[gke-wi/wi-ksa]' < "$FIX/wi-fail/iam-service-accounts-get-iam-policy--$gsa.json" || false
    # Right member, wrong role.
    ! gke_wi_has_binding 'user:ops@example.com' < "$FIX/wi-pass/iam-service-accounts-get-iam-policy--$gsa.json" || false
    # Empty policy (no bindings at all).
    ! gke_wi_has_binding 'serviceAccount:proj.svc.id.goog[a/b]' <<< '{"etag":"ACAB"}' || false
}

@test "F34 node pool metadata mode" {
    load_gke
    [ "$(gke_pool_metadata_mode "$FIX/container-clusters-describe--cl.json" pool-a)" = "GKE_METADATA" ]
    [ "$(gke_pool_metadata_mode "$FIX/wi-fail/container-clusters-describe--cl.json" pool-a)" = "GCE_METADATA" ]
    [ -z "$(gke_pool_metadata_mode "$FIX/container-clusters-describe--cl.json" nope)" ]
    echo '{"nodePools":[{"name":"legacy","config":{}}]}' > "$BATS_TEST_TMPDIR/c.json"
    [ "$(gke_pool_metadata_mode "$BATS_TEST_TMPDIR/c.json" legacy)" = "-" ]
}

@test "F34 render: check marks per hop and fix lines" {
    load_gke
    out=$(printf 'HOP\tSTATUS\tDETAIL\npod\tok\tns/p\niam-binding\tfail\tmissing\nfix\tiam-binding\tgcloud x\ngsa\tskip\tn/a\nresult\tfail\t1 hop(s) failed\n' | gke_wi_render | strip_ansi)
    [[ "$out" == *"✅ pod"* ]] || false
    [[ "$out" == *"❌ iam-binding"* ]] || false
    [[ "$out" == *"fix: gcloud x"* ]] || false
    [[ "$out" == *"chain is broken"* ]] || false
}

# --- F35: gateway ---

gw_rows() {
    gke_gateway_k8s_rows "$DATA/gateways.json" "$DATA/httproutes.json" "$DATA/services.json" \
        "$DATA/endpointslices.json" "${1:-$BATS_TEST_TMPDIR/hcp.json}"
}

@test "F35 k8s rows: gateways, routes and backends with conditions" {
    load_gke
    echo '{"items":[]}' > "$BATS_TEST_TMPDIR/hcp.json"
    run gw_rows
    [ "$status" -eq 0 ]
    [[ "$output" == *"gateway${T}gke-gateway${T}web-gw${T}Accepted=True Programmed=True${T}class=kli-test-gke-l7 addresses=203.0.113.10 listeners=1"* ]] || false
    [[ "$output" == *"gateway${T}gke-gateway${T}stuck-gw${T}Accepted=True Programmed=False(Invalid)${T}"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}stuck-gw${T}gateway-not-programmed${T}"* ]] || false
    [[ "$output" == *"httproute${T}gke-gateway${T}web-route${T}Accepted=True ResolvedRefs=True${T}parents=web-gw backends=web-svc:80"* ]] || false
    [[ "$output" == *"httproute${T}gke-gateway${T}broken-route${T}Accepted=True ResolvedRefs=False(BackendNotFound)${T}"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}broken-route${T}unresolved-backend${T}BackendNotFound: Service missing-svc not found"* ]] || false
    [[ "$output" == *"backend${T}gke-gateway${T}web-svc:80${T}endpoints=1 neg=k8s1-1a2b3c4d-gke-gateway-web-svc-80-5e6f7a8b${T}zones=europe-west4-a,europe-west4-b hcp=none selector=app=web routes=web-route"* ]] || false
    [[ "$output" == *"backend${T}gke-gateway${T}dead-svc:80${T}endpoints=0 neg=k8s1-1a2b3c4d-gke-gateway-dead-svc-80-9c8d7e6f${T}"* ]] || false
    [[ "$output" == *"backend${T}gke-gateway${T}noneg-svc:80${T}endpoints=1 neg=none${T}"* ]] || false
    [[ "$output" == *"backend${T}gke-gateway${T}missing-svc:80${T}missing${T}routes=broken-route"* ]] || false
    [[ "$output" == *"diagnosis${T}gke-gateway${T}missing-svc:80${T}service-not-found${T}"* ]] || false
}

@test "F35 k8s rows: HealthCheckPolicy targeting a Service is attached to its backend" {
    load_gke
    cat > "$BATS_TEST_TMPDIR/hcp.json" <<'JSON'
{"items":[{"apiVersion":"networking.gke.io/v1","kind":"HealthCheckPolicy",
  "metadata":{"name":"web-hc","namespace":"gke-gateway"},
  "spec":{"default":{"config":{"type":"HTTP","httpHealthCheck":{"requestPath":"/healthz","port":8080}}},
          "targetRef":{"group":"","kind":"Service","name":"web-svc"}}}]}
JSON
    run gw_rows "$BATS_TEST_TMPDIR/hcp.json"
    [[ "$output" == *"web-svc:80${T}endpoints=1 neg="*"hcp=web-hc(HTTP,path=/healthz,port=8080) selector=app=web"* ]] || false
    [[ "$output" == *"dead-svc:80"*"hcp=none"* ]] || false
}

@test "F35 k8s rows: route without any status is reported as not reconciled" {
    load_gke
    echo '{"items":[]}' > "$BATS_TEST_TMPDIR/e.json"
    echo '{"items":[{"metadata":{"name":"r","namespace":"n"},"spec":{"parentRefs":[{"name":"g"}],"rules":[{"backendRefs":[{"name":"s","port":8080}]}]}}]}' > "$BATS_TEST_TMPDIR/rt.json"
    run gke_gateway_k8s_rows "$BATS_TEST_TMPDIR/e.json" "$BATS_TEST_TMPDIR/rt.json" "$BATS_TEST_TMPDIR/e.json" "$BATS_TEST_TMPDIR/e.json" "$BATS_TEST_TMPDIR/e.json"
    [[ "$output" == *"httproute${T}n${T}r${T}Accepted=? ResolvedRefs=?${T}parents=g backends=s:8080"* ]] || false
    [[ "$output" == *"diagnosis${T}n${T}r${T}route-not-reconciled${T}"* ]] || false
}

@test "F35 backend service lookup by NEG: global and regional" {
    load_gke
    run gke_bs_for_neg k8s1-1a2b3c4d-gke-gateway-web-svc-80-5e6f7a8b < "$FIX/compute-backend-services-list.proj.json"
    [ "$output" = "gkegw1-ab12-gke-gateway-web-svc-80-zx9y8w7v6u5t${T}" ]
    run gke_bs_for_neg k8s1-1a2b3c4d-gke-gateway-dead-svc-80-9c8d7e6f < "$FIX/compute-backend-services-list.proj.json"
    [ "$output" = "gkegw1-ab12-gke-gateway-dead-svc-80-aa11bb22cc33${T}europe-west4" ]
    run gke_bs_for_neg k8s1-unknown < "$FIX/compute-backend-services-list.proj.json"
    [ -z "$output" ]
}

@test "F35 health counts from get-health" {
    load_gke
    bs="compute-backend-services-get-health--gkegw1-ab12-gke-gateway-web-svc-80-zx9y8w7v6u5t.json"
    [ "$(gke_health_counts < "$FIX/$bs")" = "1${T}0" ]
    [ "$(gke_health_counts < "$FIX/gw-unhealthy/$bs")" = "0${T}1" ]
    [ "$(gke_health_counts <<< '[{"status":{"healthStatus":[{"healthState":"HEALTHY"},{"healthState":"DRAINING"},{"healthState":"UNHEALTHY"}]}}]')" = "1${T}2" ]
    [ "$(gke_health_counts <<< '[]')" = "0${T}0" ]
}

@test "F35 diagnosis: the causes of 'no healthy upstream'" {
    load_gke
    run gke_gw_diagnose 0 k8s1-x - - none -
    [[ "$output" == "no-ready-endpoints${T}"*"no healthy upstream"* ]] || false
    run gke_gw_diagnose 2 none - - none -
    [[ "$output" == "no-neg${T}"* ]] || false
    run gke_gw_diagnose 2 k8s1-x 0 2 none "/healthz:8080"
    [[ "$output" == "health-check-mismatch${T}"* ]] || false
    [[ "$output" == *"no HealthCheckPolicy"*"HTTP GET /"* ]] || false
    [[ "$output" == *"readinessProbe: /healthz:8080"* ]] || false
    run gke_gw_diagnose 2 k8s1-x 0 2 "web-hc(HTTP,path=/ready,port=8080)" "/healthz:8080"
    [[ "$output" == *"HealthCheckPolicy web-hc(HTTP,path=/ready,port=8080); readinessProbe: /healthz:8080"* ]] || false
    run gke_gw_diagnose 2 k8s1-x 0 0 none -
    [[ "$output" == "neg-empty${T}"* ]] || false
    run gke_gw_diagnose 3 k8s1-x 2 1 none -
    [[ "$output" == "partially-unhealthy${T}1 of 3"* ]] || false
    # Healthy, or LB health unknown: nothing to say.
    run gke_gw_diagnose 2 k8s1-x 2 0 none -
    [ -z "$output" ]
    run gke_gw_diagnose 2 k8s1-x - - none -
    [ -z "$output" ]
}

# --- F36: logging ---

@test "F36 filter: k8s_container with every resource label" {
    load_gke
    run gke_logs_filter proj europe-west4 cl shop checkout-abc
    [ "$output" = 'resource.type="k8s_container" AND resource.labels.project_id="proj" AND resource.labels.location="europe-west4" AND resource.labels.cluster_name="cl" AND resource.labels.namespace_name="shop" AND resource.labels.pod_name="checkout-abc"' ]
}

@test "F36 filter: optional namespace, pod and container" {
    load_gke
    [ "$(gke_logs_filter p l c)" = 'resource.type="k8s_container" AND resource.labels.project_id="p" AND resource.labels.location="l" AND resource.labels.cluster_name="c"' ]
    [[ "$(gke_logs_filter p l c ns)" == *'cluster_name="c" AND resource.labels.namespace_name="ns"' ]] || false
    [[ "$(gke_logs_filter p l c ns pod app)" == *'pod_name="pod" AND resource.labels.container_name="app"' ]] || false
}

@test "F36 ISO duration" {
    load_gke
    [ "$(gke_iso_duration 1h)" = "PT1H" ]
    [ "$(gke_iso_duration 30m)" = "PT30M" ]
    [ "$(gke_iso_duration 90s)" = "PT90S" ]
    [ "$(gke_iso_duration 2d)" = "P2D" ]
    run gke_iso_duration "1 hour"
    [ "$status" -ne 0 ]
    run gke_iso_duration ""
    [ "$status" -ne 0 ]
}

@test "F36 console URL: encoded query, duration, project" {
    load_gke
    f=$(gke_logs_filter proj europe-west4 cl shop web-1)
    run gke_logs_url proj "$f" 30m
    [ "$output" = "https://console.cloud.google.com/logs/query;query=resource.type%3D%22k8s_container%22%20AND%20resource.labels.project_id%3D%22proj%22%20AND%20resource.labels.location%3D%22europe-west4%22%20AND%20resource.labels.cluster_name%3D%22cl%22%20AND%20resource.labels.namespace_name%3D%22shop%22%20AND%20resource.labels.pod_name%3D%22web-1%22;duration=PT30M?project=proj" ]
    # No raw character that would break the matrix parameter.
    q="${output#*;query=}"; q="${q%%;duration=*}"
    [[ "$q" != *[\ \"\;=/?]* ]] || false
}

@test "F36 entries parser: oldest first, text and JSON payloads, one line each" {
    load_gke
    run gke_logs_parse < "$FIX/logging-read.proj.json"
    [ "${#lines[@]}" -eq 3 ]
    [ "${lines[0]}" = "2026-01-01T10:00:01.000000000Z${T}WARNING${T}checkout-7d9f8c6b5d-x7k2q${T}sidecar${T}{\"level\":\"warn\",\"event\":\"retry\",\"attempt\":2}" ]
    [ "${lines[1]}" = "2026-01-01T10:00:02.000000000Z${T}INFO${T}checkout-7d9f8c6b5d-x7k2q${T}app${T}request served" ]
    [ "${lines[2]}" = "2026-01-01T10:00:03.000000000Z${T}ERROR${T}checkout-7d9f8c6b5d-x7k2q${T}app${T}panic: upstream timeout" ]
}

@test "F36 logs --plain: deleted pod by name, gcloud called with filter and freshness" {
    gke_ctx
    run "$GKE" logs checkout-7d9f8c6b5d-x7k2q -n shop --since 30m --plain
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == '# filter: resource.type="k8s_container" AND'*'namespace_name="shop" AND resource.labels.pod_name="checkout-7d9f8c6b5d-x7k2q"' ]] || false
    [[ "${lines[1]}" == "# url: https://console.cloud.google.com/logs/query;query="*";duration=PT30M?project=proj" ]] || false
    [ "${lines[2]}" = "TIMESTAMP${T}SEVERITY${T}POD${T}CONTAINER${T}MESSAGE" ]
    [[ "${lines[5]}" == *"ERROR"*"panic: upstream timeout" ]] || false
    grep -q 'gcloud logging read resource.type="k8s_container" AND .*pod_name="checkout-7d9f8c6b5d-x7k2q" --freshness=30m --limit=200 --project=proj --format=json' "$GCLOUD_STUB_LOG"
}

@test "F36 logs: --print-filter and --print-url make no gcloud logging call" {
    gke_ctx
    run "$GKE" logs web-1 -n shop --print-filter
    [[ "$output" == *'pod_name="web-1"' ]] || false
    run "$GKE" logs web-1 -n shop --since 2d --print-url
    [[ "$output" == *";duration=P2D?project=proj" ]] || false
    ! grep -q "logging read" "$GCLOUD_STUB_LOG" || false
}

@test "F36 logs: empty result prints the header only; bad --since is refused" {
    gke_ctx
    GCLOUD_STUB_SCENARIO=empty run "$GKE" logs gone -n shop --plain
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 3 ]
    run "$GKE" logs gone -n shop --since yesterday --plain
    [ "$status" -eq 0 ]
    [[ "$output" == *"invalid --since"* ]] || false
    ! grep -q "freshness=yesterday" "$GCLOUD_STUB_LOG" || false
}

# --- F37: spot ---

@test "F37 rows: termination reasons only, workloads from Scheduled events, newest first" {
    load_gke
    run gke_spot_rows "$DATA/node-events.json" "$DATA/pod-events.json" "$FIX/compute-operations-list.proj.json"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "2026-01-01T10:02:00Z${T}event${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}RemovingNode${T}gke-spot/checkout,gke-spot/queue" ]
    # 02:01:58-08:00 is 10:01:58Z: sorted between the two node events.
    [ "${lines[1]}" = "2026-01-01T10:01:58Z${T}gcloud${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}preempted${T}gke-spot/checkout,gke-spot/queue" ]
    [ "${lines[2]}" = "2026-01-01T10:00:00Z${T}event${T}gke-cl-pool-b-1a2b3c4d-x7k9${T}Shutdown${T}gke-spot/checkout,gke-spot/queue" ]
    [ "${lines[3]}" = "2025-12-31T10:02:00Z${T}gcloud${T}gke-cl-pool-b-1a2b3c4d-old1${T}preempted${T}-" ]
    [ "${#lines[@]}" -eq 4 ]
    [[ "$output" != *"NodeReady"* ]] || false
    [[ "$output" != *"q2w3"* ]] || false
}

@test "F37 rows: no events and no operations gives no rows" {
    load_gke
    echo '{"items":[]}' > "$BATS_TEST_TMPDIR/e.json"
    echo '[]' > "$BATS_TEST_TMPDIR/o.json"
    run gke_spot_rows "$BATS_TEST_TMPDIR/e.json" "$BATS_TEST_TMPDIR/e.json" "$BATS_TEST_TMPDIR/o.json"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "F37 workload name: deployment, statefulset, daemonset, bare pod" {
    load_gke
    mk() { printf '{"items":[{"reason":"Scheduled","involvedObject":{"kind":"Pod","namespace":"n","name":"%s"},"message":"Successfully assigned n/%s to node-1"}]}' "$1" "$1" > "$BATS_TEST_TMPDIR/p.json"; }
    echo '{"items":[{"reason":"Shutdown","lastTimestamp":"2026-01-01T00:00:00Z","involvedObject":{"kind":"Node","name":"node-1"}}]}' > "$BATS_TEST_TMPDIR/n.json"
    echo '[]' > "$BATS_TEST_TMPDIR/o.json"
    w() { mk "$1"; gke_spot_rows "$BATS_TEST_TMPDIR/n.json" "$BATS_TEST_TMPDIR/p.json" "$BATS_TEST_TMPDIR/o.json" | cut -f5; }
    [ "$(w api-server-7d9f8c6b5d-x7k2q)" = "n/api-server" ]
    [ "$(w redis-0)" = "n/redis" ]
    [ "$(w fluentbit-gke-x7k2q)" = "n/fluentbit-gke" ]
    [ "$(w standalone)" = "n/standalone" ]
}

# --- F38: upgrade ---

@test "F38 version compare: numeric on every component" {
    load_gke
    [ "$(gke_version_cmp 1.32.1-gke.1200000 1.31.4-gke.1183000)" = "1" ]
    [ "$(gke_version_cmp 1.31.4-gke.1183000 1.31.4-gke.1183000)" = "0" ]
    [ "$(gke_version_cmp 1.31.4-gke.900 1.31.4-gke.1183000)" = "-1" ]
    [ "$(gke_version_cmp 1.9.7-gke.1 1.10.0-gke.1)" = "-1" ]
    [ "$(gke_version_cmp 1.31.10-gke.1 1.31.9-gke.5)" = "1" ]
    [ "$(gke_version_cmp 1.31.08-gke.1 1.31.9-gke.1)" = "-1" ]
}

@test "F38 minor skew" {
    load_gke
    [ "$(gke_minor_skew 1.31.4-gke.1 1.30.8-gke.1)" = "1" ]
    [ "$(gke_minor_skew 1.31.4-gke.1 1.31.1-gke.1)" = "0" ]
    [ "$(gke_minor_skew 1.32.0-gke.1 1.29.0-gke.1)" = "3" ]
    [ "$(gke_minor_skew - 1.29.0)" = "0" ]
}

@test "F38 deprecated API metric parser" {
    load_gke
    run gke_deprecated_apis < "$DATA/metrics.txt"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 3 ]
    [[ "$output" == *"flowcontrol.apiserver.k8s.io${T}v1beta3${T}flowschemas${T}-${T}1.32"* ]] || false
    [[ "$output" == *"autoscaling${T}v2beta2${T}horizontalpodautoscalers${T}status${T}1.26"* ]] || false
    [[ "$output" == *"core${T}v1${T}componentstatuses${T}-${T}-"* ]] || false
    # Value 0 and look-alike metric names are ignored.
    [[ "$output" != *"podsecuritypolicies"* ]] || false
    run gke_deprecated_apis <<< "apiserver_request_total{code=\"200\"} 5"
    [ -z "$output" ]
}

@test "F38 upgrade rows: channel, skew, available versions, deprecations, insights" {
    load_gke
    KLI_GKE_CLUSTER=cl
    gke_deprecated_apis < "$DATA/metrics.txt" > "$BATS_TEST_TMPDIR/dep"
    run gke_upgrade_rows "$FIX/container-clusters-describe--cl.json" "$FIX/container-get-server-config.proj.json" \
        "$BATS_TEST_TMPDIR/dep" "$FIX/recommender-insights-list.proj.json"
    [ "$status" -eq 0 ]
    [[ "$output" == *"cluster${T}channel${T}REGULAR"* ]] || false
    [[ "$output" == *"cluster${T}control-plane${T}1.31.4-gke.1183000"* ]] || false
    [[ "$output" == *"nodepool${T}pool-a${T}1.31.4-gke.1183000 (in sync)"* ]] || false
    [[ "$output" == *"nodepool${T}pool-b${T}1.30.8-gke.1162000 (1 minor behind the control plane)"* ]] || false
    [[ "$output" == *"upgrade${T}channel-default${T}1.31.5-gke.1023000"* ]] || false
    [[ "$output" == *"upgrade${T}available${T}1.32.1-gke.1200000,1.31.5-gke.1023000"* ]] || false
    [[ "$output" == *"deprecated-api${T}flowcontrol.apiserver.k8s.io/v1beta3/flowschemas${T}removed in 1.32"* ]] || false
    [[ "$output" == *"deprecated-api${T}autoscaling/v2beta2/horizontalpodautoscalers/status${T}removed in 1.26"* ]] || false
    [[ "$output" == *"deprecated-api${T}core/v1/componentstatuses${T}deprecated, no removal release announced"* ]] || false
    [[ "$output" == *"insight${T}DEPRECATION_K8S_1_32_FLOWCONTROL_V1BETA3${T}"* ]] || false
    # Other clusters' insights and non-deprecation subtypes are filtered out.
    [[ "$output" != *"DEPRECATION_K8S_1_29"* ]] || false
    [[ "$output" != *"PDB_UNPROTECTED"* ]] || false
}

@test "F38 upgrade rows: degraded inputs say so, section by section" {
    load_gke
    KLI_GKE_CLUSTER=cl
    : > "$BATS_TEST_TMPDIR/empty"
    run gke_upgrade_rows "$FIX/container-clusters-describe--cl.json" "$BATS_TEST_TMPDIR/empty" \
        "$BATS_TEST_TMPDIR/missing" "$BATS_TEST_TMPDIR/empty"
    [[ "$output" == *"upgrade${T}unavailable${T}"* ]] || false
    [[ "$output" == *"deprecated-api${T}unavailable${T}"* ]] || false
    [[ "$output" == *"insight${T}unavailable${T}"* ]] || false
    echo '[]' > "$BATS_TEST_TMPDIR/ins"
    run gke_upgrade_rows "$FIX/container-clusters-describe--cl.json" "$FIX/container-get-server-config.proj.json" \
        "$BATS_TEST_TMPDIR/empty" "$BATS_TEST_TMPDIR/ins"
    [[ "$output" == *"deprecated-api${T}none${T}"* ]] || false
    [[ "$output" == *"insight${T}none${T}"* ]] || false
}

@test "F38 upgrade rows: no release channel falls back to the static version list" {
    load_gke
    KLI_GKE_CLUSTER=cl
    jq 'del(.releaseChannel)' "$FIX/container-clusters-describe--cl.json" > "$BATS_TEST_TMPDIR/c.json"
    : > "$BATS_TEST_TMPDIR/empty"
    run gke_upgrade_rows "$BATS_TEST_TMPDIR/c.json" "$FIX/container-get-server-config.proj.json" \
        "$BATS_TEST_TMPDIR/empty" "$BATS_TEST_TMPDIR/empty"
    [[ "$output" == *"cluster${T}channel${T}UNSPECIFIED"* ]] || false
    [[ "$output" == *"upgrade${T}channel-default${T}1.31.5-gke.1023000"* ]] || false
    [[ "$output" == *"upgrade${T}available${T}1.32.1-gke.1200000,1.31.5-gke.1023000"* ]] || false
}

# --- F39: pod IP ranges ---

@test "F39 CIDR capacity" {
    load_gke
    [ "$(gke_cidr_capacity 24)" = "256" ]
    [ "$(gke_cidr_capacity 14)" = "262144" ]
    [ "$(gke_cidr_capacity 32)" = "1" ]
    [ "$(gke_cidr_capacity 0)" = "4294967296" ]
    run gke_cidr_capacity 33
    [ "$status" -ne 0 ]
    run gke_cidr_capacity abc
    [ "$status" -ne 0 ]
}

@test "F39 per-node prefix from max pods (GKE table)" {
    load_gke
    [ "$(gke_pernode_prefix 110)" = "24" ]
    [ "$(gke_pernode_prefix 128)" = "24" ]
    [ "$(gke_pernode_prefix 256)" = "23" ]
    [ "$(gke_pernode_prefix 64)" = "25" ]
    [ "$(gke_pernode_prefix 32)" = "26" ]
    [ "$(gke_pernode_prefix 16)" = "27" ]
    [ "$(gke_pernode_prefix 8)" = "28" ]
    [ "$(gke_pernode_prefix "")" = "24" ]
}

@test "F39 max nodes: /24 per node by default" {
    load_gke
    [ "$(gke_max_nodes 14)" = "1024" ]
    [ "$(gke_max_nodes 20)" = "16" ]
    [ "$(gke_max_nodes 24)" = "1" ]
    [ "$(gke_max_nodes 21 26)" = "32" ]
    [ "$(gke_max_nodes 25 24)" = "0" ]
}

@test "F39 usage percent and the 80% threshold" {
    load_gke
    [ "$(gke_pct 1 16)" = "6" ]
    [ "$(gke_pct 13 16)" = "81" ]
    [ "$(gke_pct 16 16)" = "100" ]
    [ "$(gke_pct 0 0)" = "0" ]
    [ "$(gke_pct 3 0)" = "100" ]
    [ "$(gke_ips_status 80)" = "ok" ]
    [ "$(gke_ips_status 81)" = "WARN" ]
    [ "$(gke_ips_status 100)" = "WARN" ]
}

@test "F39 pools parser and Shared VPC metadata" {
    load_gke
    KLI_GKE_PROJECT=proj
    run gke_ips_pools "$FIX/container-clusters-describe--cl.json"
    [ "${lines[0]}" = "pool-a${T}pods-main${T}10.8.0.0/20${T}24${T}110" ]
    [ "${lines[1]}" = "pool-b${T}pods-small${T}10.12.0.0/25${T}26${T}32" ]
    run gke_ips_meta "$FIX/container-clusters-describe--cl.json"
    [ "${lines[0]}" = "# network=shared-net subnet=shared-subnet host_project=host-proj shared_vpc=yes" ]
    [ "${lines[1]}" = "# cluster_pod_range=pods-main cluster_pod_cidr=10.8.0.0/20 services_range=services vpc_native=true" ]
    KLI_GKE_PROJECT=host-proj
    run gke_ips_meta "$FIX/container-clusters-describe--cl.json"
    [[ "${lines[0]}" == *"shared_vpc=no" ]] || false
}

@test "F39 pools parser: pool without its own range inherits the cluster one" {
    load_gke
    echo '{"ipAllocationPolicy":{"clusterSecondaryRangeName":"pods","clusterIpv4CidrBlock":"10.0.0.0/21"},"defaultMaxPodsConstraint":{"maxPodsPerNode":"64"},"nodePools":[{"name":"p"}]}' > "$BATS_TEST_TMPDIR/c.json"
    run gke_ips_pools "$BATS_TEST_TMPDIR/c.json"
    [ "$output" = "p${T}pods${T}10.0.0.0/21${T}0${T}64" ]
    printf 'p\t3\t40\n' > "$BATS_TEST_TMPDIR/counts"
    gke_ips_pools "$BATS_TEST_TMPDIR/c.json" > "$BATS_TEST_TMPDIR/pools"
    run gke_ips_rows "$BATS_TEST_TMPDIR/pools" "$BATS_TEST_TMPDIR/counts"
    # /21 with /25 per node (64 pods): 16 nodes, 3 used.
    [ "$output" = "p${T}pods${T}10.0.0.0/21${T}/25${T}16${T}3${T}3${T}18%${T}40${T}192${T}ok" ]
}

@test "F39 node and pod counts per pool" {
    load_gke
    run gke_ips_counts "$DATA/nodes.txt" "$DATA/pods.txt"
    # hostNetwork and finished pods hold no pod IP.
    [ "${lines[0]}" = "pool-a${T}2${T}2" ]
    [ "${lines[1]}" = "pool-b${T}1${T}1" ]
    [ "${lines[2]}" = "pool-c${T}1${T}0" ]
}

@test "F39 rows: pools sharing a range exhaust it together, warn above 80%" {
    load_gke
    printf 'a\tshared\t10.0.0.0/22\t24\t110\nb\tshared\t10.0.0.0/22\t24\t110\nc\town\t10.4.0.0/22\t24\t110\nd\t-\t-\t0\t0\n' > "$BATS_TEST_TMPDIR/pools"
    printf 'a\t2\t50\nb\t2\t10\nc\t3\t20\n' > "$BATS_TEST_TMPDIR/counts"
    run gke_ips_rows "$BATS_TEST_TMPDIR/pools" "$BATS_TEST_TMPDIR/counts"
    # /22 with /24 per node: 4 nodes. a+b use all 4.
    [ "${lines[0]}" = "a${T}shared${T}10.0.0.0/22${T}/24${T}4${T}2${T}4${T}100%${T}50${T}220${T}WARN" ]
    [ "${lines[1]}" = "b${T}shared${T}10.0.0.0/22${T}/24${T}4${T}2${T}4${T}100%${T}10${T}220${T}WARN" ]
    [ "${lines[2]}" = "c${T}own${T}10.4.0.0/22${T}/24${T}4${T}3${T}3${T}75%${T}20${T}330${T}ok" ]
    [ "${lines[3]}" = "d${T}-${T}-${T}/24${T}-${T}0${T}0${T}-${T}0${T}0${T}unknown" ]
}
