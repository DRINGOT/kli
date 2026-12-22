#!/usr/bin/env bats
# kli-waste: pure functions and offline (--from-dir) runs. No cluster needed.
# Prices come from tests/unit/data/cost/pricing-test*.tsv: fake round numbers.

load ../lib/helpers

setup() {
    setup_kli_env
    export KLI_TEST_CONTEXT="dev-cluster"
    WASTE="$KLI_ROOT/libexec/kli-waste"
    DATA="$KLI_ROOT/tests/unit/data/cost"
    CAP="$DATA/capture"
    PRICES="$DATA/pricing-test.tsv"
}

load_waste() {
    # shellcheck source=kli-waste
    KLI_SOURCE_ONLY=1 source "$WASTE"
}


# --- unit conversion ---
@test "cpu_to_m: millicores, cores, fractions, nano and micro" {
    load_waste
    [ "$(cpu_to_m 100m)" = "100" ]
    [ "$(cpu_to_m 0.5)" = "500" ]
    [ "$(cpu_to_m 2)" = "2000" ]
    [ "$(cpu_to_m 1500000n)" = "1.5" ]
    [ "$(cpu_to_m 250u)" = "0.25" ]
    [ "$(cpu_to_m 1e3)" = "1000000" ]
    [ "$(cpu_to_m "")" = "0" ]
    [ "$(cpu_to_m "<none>")" = "0" ]
}

@test "mem_to_mi: binary, decimal, bytes and exponent notations" {
    load_waste
    [ "$(mem_to_mi 512Mi)" = "512" ]
    [ "$(mem_to_mi 1Gi)" = "1024" ]
    [ "$(mem_to_mi 2048Ki)" = "2" ]
    [ "$(mem_to_mi 1048576)" = "1" ]
    [ "$(mem_to_mi 1M)" = "0.954" ]
    [ "$(mem_to_mi 1000K)" = "0.954" ]
    [ "$(mem_to_mi 1000k)" = "0.954" ]
    [ "$(mem_to_mi 1G)" = "953.674" ]
    [ "$(mem_to_mi 1e3)" = "0.001" ]
    [ "$(mem_to_mi 129e6)" = "123.024" ]
    [ "$(mem_to_mi 1Ti)" = "1048576" ]
    [ "$(mem_to_mi "-")" = "0" ]
}

@test "workload_of: ReplicaSet hash is stripped, other owners are kept" {
    load_waste
    [ "$(workload_of ReplicaSet api-7d9f8c6b5 7d9f8c6b5 api-7d9f8c6b5-x)" = "deployment/api" ]
    [ "$(workload_of ReplicaSet canary-abc R:abc canary-abc-x)" = "rollout/canary" ]
    [ "$(workload_of ReplicaSet standalone-rs - standalone-rs-x)" = "replicaset/standalone-rs" ]
    [ "$(workload_of StatefulSet db - db-0)" = "statefulset/db" ]
    [ "$(workload_of DaemonSet kindnet - kindnet-abc)" = "daemonset/kindnet" ]
    [ "$(workload_of Job migrate - migrate-abc)" = "job/migrate" ]
    [ "$(workload_of - - - solo)" = "pod/solo" ]
    [ "$(workload_of Node cp - etcd-cp)" = "pod/etcd-cp" ]
}

@test "usage_stat: max under 20 samples, nearest-rank p95 from 20 on" {
    load_waste
    [ "$(usage_stat 3 9 4)" = "9" ]
    [ "$(usage_stat 7)" = "7" ]
    # shellcheck disable=SC2046
    [ "$(usage_stat $(seq 1 19))" = "19" ]
    # shellcheck disable=SC2046
    [ "$(usage_stat $(seq 1 20))" = "19" ]
    # shellcheck disable=SC2046
    [ "$(usage_stat $(seq 100 -1 1))" = "95" ]
}

@test "suggest_cpu / suggest_mem: headroom, floors and rounding steps" {
    load_waste
    [ "$(suggest_cpu 0)" = "10" ]
    [ "$(suggest_cpu 37)" = "50" ]
    [ "$(suggest_cpu 50 1)" = "50" ]
    [ "$(suggest_cpu 100)" = "130" ]
    [ "$(suggest_cpu 101)" = "140" ]
    [ "$(suggest_cpu 100 2)" = "200" ]
    [ "$(suggest_mem 0)" = "16" ]
    [ "$(suggest_mem 100)" = "136" ]
    [ "$(suggest_mem 210)" = "288" ]
    [ "$(suggest_mem 2000)" = "2688" ]
}

@test "monthly_cost: 730 h/month, n/a as soon as a price is unknown" {
    load_waste
    [ "$(monthly_cost 1000 1024 1 0.5)" = "1095.00" ]
    [ "$(monthly_cost 250 1024 0.10 0.01)" = "25.55" ]
    [ "$(monthly_cost 1000 1024 n/a 1)" = "n/a" ]
    [ "$(monthly_cost 1000 1024 1 "")" = "n/a" ]
}

@test "node_family and currency_symbol" {
    load_waste
    [ "$(node_family e2-standard-4)" = "e2" ]
    [ "$(node_family n2d-highmem-8)" = "n2d" ]
    [ -z "$(node_family "<none>")" ]
    [ "$(currency_symbol EUR)" = "€" ]
    [ "$(currency_symbol USD)" = "\$" ]
}

@test "pricing_file: user config overrides the shipped table" {
    load_waste
    [ "$(pricing_file europe-west4)" = "$KLI_ROOT/share/pricing/gke-europe-west4.tsv" ]
    mkdir -p "$KLI_CONFIG_DIR/pricing"
    cp "$PRICES" "$KLI_CONFIG_DIR/pricing/gke-europe-west4.tsv"
    [ "$(pricing_file europe-west4)" = "$KLI_CONFIG_DIR/pricing/gke-europe-west4.tsv" ]
    run pricing_file nowhere-1
    [ "$status" -ne 0 ]
}

@test "shipped pricing table: every row has a source and a date, and only n/a or numbers" {
    f="$KLI_ROOT/share/pricing/gke-europe-west4.tsv"
    run awk -F'\t' '
        /^#/ || $1 == "family" { next }
        NF != 8 { print "bad column count: " $0; bad = 1 }
        { for (i = 2; i <= 5; i++) if ($i != "n/a" && $i !~ /^[0-9]+(\.[0-9]+)?$/) { print "bad price: " $0; bad = 1 } }
        $7 !~ /^https:\/\/cloud\.google\.com\// { print "no official source: " $0; bad = 1 }
        $8 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ { print "no date: " $0; bad = 1 }
        { n++ }
        END { if (n < 1) { print "no rows"; bad = 1 } exit bad }' "$f"
    [ "$status" -eq 0 ]
}

@test "detect_autopilot: only when every node is named gk3-*" {
    load_waste
    printf 'gk3-a-pool-1 <none> <none> <none> europe-west4\ngk3-a-pool-2 <none> <none> <none> europe-west4\n' > "$BATS_TEST_TMPDIR/ap.txt"
    detect_autopilot "$BATS_TEST_TMPDIR/ap.txt"
    ! detect_autopilot "$CAP/nodes.txt" || false
    ! detect_autopilot "$BATS_TEST_TMPDIR/missing.txt" || false
}

# --- F40 waste ---
@test "waste --plain: header, per-workload sums, sorted by absolute waste" {
    run "$WASTE" waste --plain --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE	WORKLOAD	PODS	CPU_REQ_M	CPU_USED_M	CPU_WASTE_M	MEM_REQ_MI	MEM_USED_MI	MEM_WASTE_MI	WASTE_PCT" ]
    [ "${lines[1]}" = "shop	deployment/api	2	1200	59	1141	1152	198	954	93" ]
    # CPU is under-provisioned (300m used for 250m): waste floors at 0, memory still counts.
    [ "${lines[2]}" = "shop	statefulset/db	1	250	300	0	1024	210	814	40" ]
    [ "${lines[3]}" = "batch	pod/solo	1	0	1	0	0	2	0	0" ]
    [ "${#lines[@]}" -eq 4 ]
}

@test "waste: system namespaces are hidden unless --all or -n" {
    run "$WASTE" waste --plain --from-dir "$CAP"
    [[ "$output" != *"kube-system"* ]] || false
    run "$WASTE" waste --plain --all --from-dir "$CAP"
    [ "${lines[1]}" = "kube-system	deployment/coredns	1	4000	5	3995	8192	20	8172	100" ]
    run "$WASTE" waste --plain -n kube-system --from-dir "$CAP"
    [ "${#lines[@]}" -eq 2 ]
    [[ "${lines[1]}" == "kube-system	deployment/coredns"* ]] || false
}

@test "waste: pods that are not Running or have no metrics are left out" {
    run "$WASTE" waste --plain --from-dir "$CAP"
    [[ "$output" != *"stuck"* ]] || false
    [[ "$output" != *"nodata"* ]] || false
}

@test "waste: samples in one file separated by --- and pod-level (4 column) top output" {
    d="$BATS_TEST_TMPDIR/cap"; mkdir -p "$d"
    cp "$CAP/pods.json" "$d/"
    {
        printf 'shop api-7d9f8c6b5-aaaaa 32m 100Mi\nshop db-0 300m 200Mi\n---\n'
        printf 'shop api-7d9f8c6b5-aaaaa 38m 110Mi\nshop db-0 280m 210Mi\n'
    } > "$d/top.txt"
    run "$WASTE" waste --plain -n shop --from-dir "$d"
    [ "$status" -eq 0 ]
    [ "${lines[1]}" = "shop	deployment/api	1	600	38	562	576	110	466	91" ]
    [ "${lines[2]}" = "shop	statefulset/db	1	250	300	0	1024	210	814	40" ]
}

@test "waste: no usage samples means one clear line and exit 0" {
    d="$BATS_TEST_TMPDIR/cap"; mkdir -p "$d"
    cp "$CAP/pods.json" "$d/"
    run "$WASTE" waste --plain --from-dir "$d"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"Metrics Server not available"* ]] || false
}

@test "waste: metrics-server missing on the cluster side is one clear line, exit 0" {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/bash\n[[ "$1" == "top" ]] && { echo "error: Metrics API not available" >&2; exit 1; }\necho "{\\"items\\":[]}"\n' \
        > "$BATS_TEST_TMPDIR/bin/kubectl"
    chmod +x "$BATS_TEST_TMPDIR/bin/kubectl"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$WASTE" waste --plain --samples 1
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"Metrics Server not available"* ]] || false
    [[ "$output" != *"Metrics API"* ]] || false
}

@test "waste without jq: custom-columns capture gives the same table" {
    d="$BATS_TEST_TMPDIR/cap"; mkdir -p "$d"
    cp "$CAP"/top-*.txt "$d/"
    cat > "$d/pods.txt" <<'EOF'
shop          api-7d9f8c6b5-aaaaa        ReplicaSet    apps/v1   api-7d9f8c6b5        7d9f8c6b5    <none>   gke-e2-a      Running   500m,0.1   512Mi,64Mi
shop          api-7d9f8c6b5-bbbbb        ReplicaSet    apps/v1   api-7d9f8c6b5        7d9f8c6b5    <none>   gke-n2-spot   Running   500m,0.1   512Mi,64Mi
shop          db-0                       StatefulSet   apps/v1   db                   <none>       <none>   gke-e2-a      Running   250m       1Gi
shop          stuck                      <none>        <none>    <none>               <none>       <none>   <none>        Pending   8          64Gi
kube-system   coredns-5d78c9869d-xxxxx   ReplicaSet    apps/v1   coredns-5d78c9869d   5d78c9869d   <none>   gke-e2-a      Running   4          8Gi
batch         solo                       <none>        <none>    <none>               <none>       <none>   bare-node     Running   <none>     <none>
EOF
    KLI_WASTE_NO_JQ=1 run "$WASTE" waste --plain --from-dir "$d"
    [ "$status" -eq 0 ]
    [ "${lines[1]}" = "shop	deployment/api	2	1200	59	1141	1152	198	954	93" ]
    [ "${lines[2]}" = "shop	statefulset/db	1	250	300	0	1024	210	814	40" ]
    [ "${lines[3]}" = "batch	pod/solo	1	0	1	0	0	2	0	0" ]
}

@test "capture format: the pod table never carries env values" {
    load_waste
    run jq -r "$JQ_PODS" "$CAP/pods.json"
    [ "$status" -eq 0 ]
    [[ "$output" != *"must-never-reach-disk"* ]] || false
    [[ "$output" == *"api-7d9f8c6b5-aaaaa"* ]] || false
}

# --- F41 cost ---
@test "cost --plain: disclaimer first, then the math from the test pricing file" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "# ESTIMATE ONLY"* ]] || false
    [[ "${lines[0]}" == *"730 h/month"* ]] || false
    [[ "${lines[1]}" == "# pricing: $PRICES | region: europe-west4 | currency: EUR | mode: standard" ]] || false
    [ "${lines[2]}" = "# source: test://fake-prices" ]
    [ "${lines[3]}" = "# retrieved: 2000-01-01" ]
    [ "${lines[4]}" = "NAMESPACE	WORKLOAD	PODS	FAMILY	SPOT	CPU_REQ_M	MEM_REQ_MI	COST_MONTH	WASTE_MONTH	CURRENCY" ]
    # default row: (0.2 x 1.00 + 0.25 x 0.10) x 730; no metrics, so no waste figure.
    [ "${lines[5]}" = "tools	deployment/nodata	1	default	no	200	256	164.25	n/a	EUR" ]
    # e2 on-demand: (0.25 x 0.10 + 1 x 0.01) x 730; waste = 814Mi of memory.
    [ "${lines[6]}" = "shop	statefulset/db	1	e2	no	250	1024	25.55	5.80	EUR" ]
    [ "${lines[7]}" = "batch	pod/solo	1	default	no	0	0	0.00	0.00	EUR" ]
    # One replica sits on n2 spot, which has no spot price: the workload is n/a, not a partial sum.
    [ "${lines[8]}" = "shop	deployment/api	2	mixed	mixed	1200	1152	n/a	n/a	EUR" ]
}

@test "cost: spot nodes use the spot columns (--family e2)" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --family e2 -n shop
    [ "$status" -eq 0 ]
    # 600m/576Mi on-demand (47.90625) + the same on spot (9.58125)
    [[ "$output" == *"shop	deployment/api	2	e2	mixed	1200	1152	57.49	"* ]] || false
}

@test "cost --autopilot: every pod is priced with the autopilot row" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --autopilot -n shop
    [ "$status" -eq 0 ]
    [[ "$output" == *"mode: autopilot"* ]] || false
    [[ "$output" == *"shop	deployment/api	2	autopilot	mixed	1200	1152	287.44	"* ]] || false
}

@test "cost: autopilot is detected from gk3- node names" {
    d="$BATS_TEST_TMPDIR/cap"; mkdir -p "$d"
    cp "$CAP/pods.json" "$CAP"/top-*.txt "$d/"
    sed -e 's/^gke-e2-a /gk3-e2-a /' -e 's/^gke-n2-spot/gk3-n2-spot/' -e 's/^bare-node/gk3-bare/' "$CAP/nodes.txt" > "$d/nodes.txt"
    run "$WASTE" cost --plain --from-dir "$d" --pricing "$PRICES"
    [[ "$output" == *"mode: autopilot"* ]] || false
}

@test "cost --by namespace: totals, n/a when one workload is unpriced" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --by namespace
    [ "$status" -eq 0 ]
    [ "${lines[4]}" = "NAMESPACE	WORKLOADS	PODS	CPU_REQ_M	MEM_REQ_MI	COST_MONTH	WASTE_MONTH	CURRENCY" ]
    [ "${lines[5]}" = "tools	1	1	200	256	164.25	n/a	EUR" ]
    [ "${lines[6]}" = "batch	1	1	0	0	0.00	0.00	EUR" ]
    [ "${lines[7]}" = "shop	2	3	1450	2176	n/a	n/a	EUR" ]
}

@test "cost: no default row and no instance-type label means n/a; file currency is shown as is" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$DATA/pricing-test-nodefault.tsv"
    [ "$status" -eq 0 ]
    [[ "$output" == *"currency: USD"* ]] || false
    [[ "$output" == *"tools	deployment/nodata	1	-	no	200	256	n/a	n/a	USD"* ]] || false
    [[ "$output" == *"shop	statefulset/db	1	e2	no	250	1024	25.55	5.80	USD"* ]] || false
}

@test "cost: the shipped table has no price, so every amount is n/a and says so" {
    run "$WASTE" cost --plain --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"# pricing: $KLI_ROOT/share/pricing/gke-europe-west4.tsv"* ]] || false
    [[ "$output" == *"currency: n/a"* ]] || false
    [[ "$output" == *"# source: https://cloud.google.com/"* ]] || false
    [[ "$output" == *"no usable price"* ]] || false
    run bash -c "'$WASTE' cost --plain --from-dir '$CAP' | grep -v '^#' | tail -n +2 | awk -F'\t' '\$8 != \"n/a\" || \$9 != \"n/a\" || \$10 != \"n/a\"'"
    [ -z "$output" ]
}

@test "cost: warns when nodes are in another region than the pricing table" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --region us-central1
    [[ "$output" == *"# warning: nodes are in europe-west4 but the pricing table is for us-central1"* ]] || false
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES"
    [[ "$output" != *"# warning"* ]] || false
}

@test "cost --usage: observed usage is priced instead of requests" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --usage -n shop
    [[ "$output" == *"list price x observed usage"* ]] || false
    # db: (0.3 x 0.10 + 210/1024 x 0.01) x 730 = 23.397...
    [[ "$output" == *"shop	statefulset/db	1	e2	no	250	1024	23.40	5.80	EUR"* ]] || false
}

@test "cost preview: per-pod breakdown and the disclaimer (what the UI shows)" {
    run "$WASTE" cost --preview shop statefulset/db --from-dir "$CAP" --pricing "$PRICES"
    [ "$status" -eq 0 ]
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"db-0"* ]] || false
    [[ "$out" == *"unit price (EUR): 0.10 /vCPU-hour, 0.01 /GB-hour"* ]] || false
    [[ "$out" == *"ESTIMATE ONLY"* ]] || false
    [[ "$out" == *"source: test://fake-prices"* ]] || false
    [[ "$out" == *"retrieved: 2000-01-01"* ]] || false
}

# --- F42 rightsize ---
@test "rightsize --plain: deterministic suggestions from the captured samples" {
    run "$WASTE" rightsize --plain --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "NAMESPACE	WORKLOAD	CONTAINER	CPU_REQ	CPU_SUGGESTED	MEM_REQ	MEM_SUGGESTED	CPU_LIM	CPU_LIM_SUGGESTED	MEM_LIM	MEM_LIM_SUGGESTED	ARGOCD_APP" ]
    # app: busiest replica 37m/100Mi x 1.3 -> 50m/136Mi; limits keep their x2 ratio.
    [ "${lines[1]}" = "shop	deployment/api	app	500m	50m	512Mi	136Mi	1000m	100m	1024Mi	288Mi	shop-prod" ]
    # sidecar: floors (10m / 16Mi), no limits to touch.
    [ "${lines[2]}" = "shop	deployment/api	sidecar	100m	10m	64Mi	16Mi	-	-	-	-	shop-prod" ]
    # db: CPU is under-provisioned and left alone; a bare instance label is not ArgoCD.
    [ "${lines[3]}" = "shop	statefulset/db	db	250m	250m	1024Mi	288Mi	-	-	-	-	-" ]
    [ "${#lines[@]}" -eq 4 ]
}

@test "rightsize --headroom changes the suggestion" {
    run "$WASTE" rightsize --plain --from-dir "$CAP" --headroom 2
    [ "${lines[1]}" = "shop	deployment/api	app	500m	75m	512Mi	200Mi	1000m	150m	1024Mi	416Mi	shop-prod" ]
}

@test "rightsize --patch: YAML for Git with the ArgoCD warning" {
    run "$WASTE" rightsize --patch --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"kli never changes the live object"* ]] || false
    [[ "$output" == *'# ArgoCD: managed by application "shop-prod". A live change would be reverted'* ]] || false
    [[ "$output" == *"GitOps repository"* ]] || false
    [[ "$output" == *"kind: Deployment"* ]] || false
    [[ "$output" == *"kind: StatefulSet"* ]] || false
    expected="spec:
  template:
    spec:
      containers:
        - name: app
          resources:
            requests:
              cpu: 50m  # was 500m, observed 37m
              memory: 136Mi  # was 512Mi, observed 100Mi
            limits:
              cpu: 100m  # was 1000m
              memory: 288Mi  # was 1024Mi
        - name: sidecar
          resources:
            requests:
              cpu: 10m  # was 100m, observed 2m
              memory: 16Mi  # was 64Mi, observed 10Mi"
    [[ "$output" == *"$expected"* ]] || false
    # The unchanged CPU request of db is not part of its patch.
    db=$(printf '%s\n' "$output" | sed -n '/kind: StatefulSet/,$p')
    [[ "$db" == *"memory: 288Mi  # was 1024Mi, observed 210Mi"* ]] || false
    [[ "$db" != *"cpu:"* ]] || false
}

@test "rightsize --export: one patch file per workload" {
    out="$BATS_TEST_TMPDIR/patches"
    run "$WASTE" rightsize --export "$out" --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [ -s "$out/shop-deployment-api.yaml" ]
    [ -s "$out/shop-statefulset-db.yaml" ]
    [ "$(find "$out" -type f | wc -l | tr -d ' ')" = "2" ]
    grep -q '^kind: Deployment$' "$out/shop-deployment-api.yaml"
    grep -q 'ArgoCD: managed by application "shop-prod"' "$out/shop-deployment-api.yaml"
    ! grep -q 'ArgoCD' "$out/shop-statefulset-db.yaml" || false
}

@test "rightsize preview: patch plus the ArgoCD banner" {
    run "$WASTE" rightsize --preview shop deployment/api --from-dir "$CAP"
    out=$(printf '%s\n' "$output" | strip_ansi)
    [[ "$out" == *"ArgoCD-managed: a live change would be reverted"* ]] || false
    [[ "$out" == *"cpu: 50m  # was 500m"* ]] || false
    [[ "$out" != *"StatefulSet"* ]] || false
}

@test "rightsize: bare pods get a Pod-shaped snippet" {
    d="$BATS_TEST_TMPDIR/cap"; mkdir -p "$d"
    cat > "$d/pods.json" <<'EOF'
{"items":[{"metadata":{"namespace":"batch","name":"solo"},
  "spec":{"nodeName":"n","containers":[{"name":"main","resources":{"requests":{"cpu":"1","memory":"1Gi"}}}]},
  "status":{"phase":"Running"}}]}
EOF
    printf 'batch solo main 100m 100Mi\n' > "$d/top.txt"
    run "$WASTE" rightsize --patch --from-dir "$d"
    expected="kind: Pod
metadata:
  name: solo
  namespace: batch
spec:
  containers:
    - name: main
      resources:
        requests:
          cpu: 130m  # was 1000m, observed 100m
          memory: 136Mi  # was 1024Mi, observed 100Mi"
    [[ "$output" == *"$expected"* ]] || false
}

@test "the module only ever runs read-only kubectl verbs" {
    run grep -nE 'kubectl[[:space:]]+(apply|patch|set|edit|scale|delete|replace|annotate|label|rollout|create)' "$WASTE"
    [ "$status" -ne 0 ]
    verbs=$(grep -v '^[[:space:]]*#' "$WASTE" | grep -oE 'kubectl +[a-z-]+' | awk '{print $2}' | sort -u | tr '\n' ' ')
    [ "$verbs" = "describe get top " ]
}

# --- F43 idle ---
@test "idle --plain: every category, and nothing that is referenced" {
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "CATEGORY	NAMESPACE	KIND/NAME	DETAIL" ]
    [[ "${lines[1]}" == "pvc-unused	app	pvc/forgotten	"* ]] || false
    [[ "${lines[2]}" == "lb-no-endpoints	app	service/lb-dead	"* ]] || false
    [[ "${lines[3]}" == "deploy-scaled-zero	app	deployment/parked-nomf	replicas=0 for ~45d (since 2026-12-01T08:00:00Z, last condition change)" ]] || false
    [[ "${lines[4]}" == "deploy-scaled-zero	app	deployment/parked-old	replicas=0 for ~14d (since 2027-01-01T00:00:00Z, replicas owner last write)" ]] || false
    [[ "${lines[5]}" == "job-no-ttl	app	job/migrate	"* ]] || false
    [[ "${lines[6]}" == "orphan-configmap	app	configmap/lonely-config	"*"may be referenced externally" ]] || false
    [[ "${lines[7]}" == "orphan-configmap	other	configmap/env-config	"* ]] || false
    [[ "${lines[8]}" == "orphan-secret	app	secret/lonely-secret	"*"may be referenced externally" ]] || false
    [ "${#lines[@]}" -eq 9 ]
}

@test "idle: --days moves the scaled-to-zero threshold" {
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle" --days 0
    [[ "$output" == *"deployment/parked-recent	replicas=0 for ~1d"* ]] || false
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle" --days 30
    [[ "$output" == *"deployment/parked-nomf"* ]] || false
    [[ "$output" != *"deployment/parked-old"* ]] || false
    [[ "$output" != *"deployment/serving"* ]] || false
}

@test "idle: system namespaces only with --all; -n filters" {
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle"
    [[ "$output" != *"system-claim"* ]] || false
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle" --all
    [[ "$output" == *"pvc-unused	kube-system	pvc/system-claim"* ]] || false
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle" -n other
    [ "${#lines[@]}" -eq 2 ]
    [[ "${lines[1]}" == "orphan-configmap	other	configmap/env-config"* ]] || false
}

@test "idle: secret values never appear in the output" {
    KLI_WASTE_NOW=1800000000 run "$WASTE" idle --plain --from-dir "$DATA/idle" --all
    [[ "$output" != *"c2VjcmV0"* ]] || false
}

@test "idle without jq: one clear line, exit 0" {
    KLI_WASTE_NO_JQ=1 run "$WASTE" idle --plain --from-dir "$DATA/idle"
    [ "$status" -eq 0 ]
    [[ "$output" == *"requires jq"* ]] || false
    KLI_WASTE_NO_JQ=1 run "$WASTE" rightsize --plain --from-dir "$CAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"requires jq"* ]] || false
}

# --- CLI ---
@test "unknown subcommand prints usage and exits 2; --help exits 0" {
    run "$WASTE" bogus
    [ "$status" -eq 2 ]
    [[ "$output" == *"Usage: kli-waste"* ]] || false
    run "$WASTE" --help
    [ "$status" -eq 0 ]
    run "$WASTE" waste --help
    [ "$status" -eq 0 ]
}

@test "config keys feed the defaults (headroom)" {
    write_config 'headroom=2'
    run "$WASTE" rightsize --plain --from-dir "$CAP"
    [[ "${lines[1]}" == "shop	deployment/api	app	500m	75m	"* ]] || false
}

@test "a trailing option without its value does not hang" {
    run "$WASTE" waste --plain --from-dir "$CAP" -n
    [ "$status" -eq 0 ]
}

# --- list prices from the Cloud Billing catalog (fake gcloud, fake curl) ---
# The fake curl serves tests/unit/data/cost/catalog: fake round numbers. It
# answers "API disabled" until $CATALOG_ENABLED exists, when that is set.
catalog_env() {
    command -v jq >/dev/null 2>&1 || skip "jq not installed"
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    cat > "$BATS_TEST_TMPDIR/bin/curl" <<SH
#!/bin/bash
echo "curl \$*" >> "$BATS_TEST_TMPDIR/curl.log"
# The header file must carry the token and the quota project.
for a in "\$@"; do [[ "\$a" == @* ]] && cat "\${a#@}" >> "$BATS_TEST_TMPDIR/curl.headers"; done
if [[ -n "\${CATALOG_ENABLED:-}" && ! -e "\$CATALOG_ENABLED" ]]; then cat "$DATA/catalog/disabled.json"; exit 0; fi
if [[ "\$*" == *"CCD8-9BF1-090E"* ]]; then cat "$DATA/catalog/gke.json"; exit 0; fi
if [[ "\$*" == *"pageToken=page2"* ]]; then cat "$DATA/catalog/page2.json"; else cat "$DATA/catalog/page1.json"; fi
SH
    chmod +x "$BATS_TEST_TMPDIR/bin/curl"
    export PATH="$BATS_TEST_TMPDIR/bin:$KLI_ROOT/tests/stubs:$PATH"
    export GCLOUD_STUB_LOG="$BATS_TEST_TMPDIR/gcloud.log"
    export KLI_TEST_CONTEXT="gke_demo-proj_europe-west4_demo"
    TABLE="$KLI_STATE_DIR/pricing/gke-europe-west4.tsv"
}

@test "update-prices: every page is read and only predefined family SKUs of the region are kept" {
    catalog_env
    run "$WASTE" cost --update-prices
    [ "$status" -eq 0 ]
    [[ "$output" == *"5 machine families priced for europe-west4"* ]] || false
    # One Kubernetes Engine page, two Compute Engine pages.
    [ "$(grep -c '^curl ' "$BATS_TEST_TMPDIR/curl.log")" -eq 3 ]
    # Autopilot general-purpose pods: mCPU price x1000; other classes left out.
    grep -q $'^autopilot\t0.05\t0.005\t0.01\tn/a\tUSD\t' "$TABLE"
    # e2: on-demand and spot, both resources, from two different pages.
    grep -q $'^e2\t0.02\t0.003\t0.006\t0.001\tUSD\t' "$TABLE"
    # A family with one SKU only: the other cells stay n/a, never a guess.
    grep -q $'^n2d\t0.03\tn/a\tn/a\tn/a\tUSD\t' "$TABLE"
    grep -q $'^n1\t1.5\tn/a\tn/a\tn/a\tUSD\t' "$TABLE"
    # Decimal GB is converted to GiB so the column keeps one unit.
    grep -q $'^c4d\tn/a\t0.001073742\tn/a\tn/a\tUSD\t' "$TABLE"
    # Custom, sole-tenancy, commitment, other regions and tiered SKUs are left out.
    ! grep -q -E '0\.099|0\.077|0\.055|0\.088|^n4' "$TABLE" || false
    # Source and date on every row.
    grep -q $'^e2\t.*\thttps://cloudbilling.googleapis.com/.*\t20[0-9-]*$' "$TABLE"
}

@test "update-prices: the token and the quota project travel in a header file, not on the command line" {
    catalog_env
    run "$WASTE" cost --update-prices
    grep -q '^Authorization: Bearer stub-token$' "$BATS_TEST_TMPDIR/curl.headers"
    grep -q '^x-goog-user-project: demo-proj$' "$BATS_TEST_TMPDIR/curl.headers"
    ! grep -q 'stub-token' "$BATS_TEST_TMPDIR/curl.log" || false
}

@test "update-prices: an interrupted download leaves no token file behind" {
    catalog_env
    # This curl notes the header file, then stops kli-waste as Ctrl-C would.
    cat > "$BATS_TEST_TMPDIR/bin/curl" <<SH
#!/bin/bash
for a in "\$@"; do [[ "\$a" == @* ]] && echo "\${a#@}" >> "$BATS_TEST_TMPDIR/hdr.path"; done
kill -TERM \$PPID
sleep 1
SH
    run "$WASTE" cost --update-prices
    [ "$status" -eq 143 ]
    hdr=$(head -n 1 "$BATS_TEST_TMPDIR/hdr.path")
    [ -n "$hdr" ]
    [ ! -e "$hdr" ]
}

@test "update-prices: kli cost uses the downloaded table, a user table still wins" {
    catalog_env
    "$WASTE" cost --update-prices 2>/dev/null
    run "$WASTE" cost --plain --from-dir "$CAP"
    [[ "$output" == *"# pricing: $TABLE"* ]] || false
    [[ "$output" == *"currency: USD"* ]] || false
    mkdir -p "$KLI_CONFIG_DIR/pricing"; cp "$PRICES" "$KLI_CONFIG_DIR/pricing/gke-europe-west4.tsv"
    run "$WASTE" cost --plain --from-dir "$CAP"
    [[ "$output" == *"# pricing: $KLI_CONFIG_DIR/pricing/gke-europe-west4.tsv"* ]] || false
}

@test "update-prices: API not enabled prints the command and enables nothing" {
    catalog_env
    export CATALOG_ENABLED="$BATS_TEST_TMPDIR/enabled"
    run "$WASTE" cost --update-prices
    [ "$status" -eq 4 ]
    [[ "$output" == *"not enabled on"*"demo-proj"* ]] || false
    [[ "$output" == *"gcloud services enable cloudbilling.googleapis.com --project demo-proj"* ]] || false
    ! grep -q 'services enable' "$GCLOUD_STUB_LOG" || false
    [ ! -e "$TABLE" ]
}

@test "update-prices --enable-api: asks, enables on yes, audits it, then downloads" {
    catalog_env
    export CATALOG_ENABLED="$BATS_TEST_TMPDIR/enabled" GCLOUD_STUB_ENABLED_FILE="$BATS_TEST_TMPDIR/enabled"
    run bash -c "echo y | '$WASTE' cost --update-prices --enable-api"
    [ "$status" -eq 0 ]
    grep -q 'gcloud services enable cloudbilling.googleapis.com --project demo-proj' "$GCLOUD_STUB_LOG"
    grep -q $'\t0\tgcloud services enable cloudbilling.googleapis.com --project demo-proj' "$KLI_STATE_DIR/audit.log"
    grep -q '^e2' "$TABLE"
}

@test "update-prices --enable-api: answering no enables nothing" {
    catalog_env
    export CATALOG_ENABLED="$BATS_TEST_TMPDIR/enabled" GCLOUD_STUB_ENABLED_FILE="$BATS_TEST_TMPDIR/enabled"
    run bash -c "echo n | '$WASTE' cost --update-prices --enable-api"
    [ "$status" -eq 1 ]
    ! grep -q 'services enable' "$GCLOUD_STUB_LOG" || false
    [ ! -e "$TABLE" ]
}

@test "update-prices --enable-api: read-only refuses to enable, exit 3" {
    catalog_env
    export CATALOG_ENABLED="$BATS_TEST_TMPDIR/enabled"
    KLI_READONLY=1 run bash -c "echo y | '$WASTE' cost --update-prices --enable-api"
    [ "$status" -eq 3 ]
    [[ "$output" == *"Read-only"* ]] || false
    ! grep -q 'services enable' "$GCLOUD_STUB_LOG" || false
}

@test "update-prices --enable-api: a failed enable is reported, nothing written" {
    catalog_env
    export CATALOG_ENABLED="$BATS_TEST_TMPDIR/enabled" GCLOUD_STUB_ENABLE_RC=1
    run bash -c "echo y | '$WASTE' cost --update-prices --enable-api"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Could not enable it"* ]] || false
    grep -q $'\t1\tgcloud services enable' "$KLI_STATE_DIR/audit.log"
    [ ! -e "$TABLE" ]
}

@test "update-prices: without gcloud it says what is missing" {
    catalog_env
    GCLOUD_STUB_NO_AUTH=1 run "$WASTE" cost --update-prices
    [ "$status" -eq 1 ]
    [[ "$output" == *"needs gcloud"* ]] || false
}


# --- grouping by label, currency, trend ---
label_capture() {
    LCAP="$BATS_TEST_TMPDIR/cap"
    cp -r "$CAP" "$LCAP"
    printf 'NS NAME LABEL\nshop api-7d9f8c6b5-aaaaa checkout\nshop api-7d9f8c6b5-bbbbb checkout\nshop db-0 data\nshop stuck <none>\nbatch solo data\ntools nodata-6c5f7d8b9-zzzzz <none>\n' > "$LCAP/labels.txt"
}

@test "cost --by label:KEY: totals per label value across namespaces, (none) for unlabelled pods" {
    label_capture
    run "$WASTE" cost --plain --from-dir "$LCAP" --pricing "$PRICES" --by label:team
    [ "$status" -eq 0 ]
    [[ "$output" == *"# grouped by pod label: team"* ]] || false
    [[ "$output" == *"LABEL_VALUE	WORKLOADS	PODS	CPU_REQ_M	MEM_REQ_MI	COST_MONTH	WASTE_MONTH	CURRENCY"* ]] || false
    # db (shop) and solo (batch) share the value: one group over two namespaces.
    [[ "$output" == *"data	2	2	250	1024	25.55	5.80	EUR"* ]] || false
    [[ "$output" == *"(none)	1	1	200	256	164.25	n/a	EUR"* ]] || false
    [[ "$output" == *"checkout	1	2	1200	1152	n/a	n/a	EUR"* ]] || false
}

@test "cost --by label: the key comes from the config, a missing or odd key is one line" {
    label_capture
    write_config 'cost_label=team'
    run "$WASTE" cost --plain --from-dir "$LCAP" --pricing "$PRICES" --by label
    [[ "$output" == *"# grouped by pod label: team"* ]] || false
    write_config 'learn=off'
    run "$WASTE" cost --plain --from-dir "$LCAP" --by label
    [ "$status" -eq 2 ]
    [[ "$output" == *"needs a label key"* ]] || false
    run "$WASTE" cost --plain --from-dir "$LCAP" --by 'label:team;rm'
    [ "$status" -eq 2 ]
    run "$WASTE" cost --plain --from-dir "$LCAP" -l 'a=b,$(x)'
    [ "$status" -eq 2 ]
}

@test "cost history: one snapshot per day and scope, the reference is the newest one old enough" {
    load_waste
    printf 'shop\t100.00\tEUR\ntools\t50.00\tEUR\nbad\tn/a\tEUR\n' | KLI_NOW=$((100 * 86400)) cost_history_save namespace
    printf 'shop\t110.00\tEUR\n' | KLI_NOW=$((100 * 86400 + 60)) cost_history_save namespace
    printf 'shop\t150.00\tEUR\n' | KLI_NOW=$((105 * 86400)) cost_history_save namespace
    printf 'shop\t999.00\tEUR\n' | KLI_NOW=$((105 * 86400)) cost_history_save label:team
    # Same day replaces; unpriced groups are not kept.
    [ "$(grep -c . "$(cost_history_file)")" -eq 3 ]
    run env KLI_NOW=$((108 * 86400)) bash -c "KLI_SOURCE_ONLY=1 source '$WASTE'; cost_history_ref namespace 7 EUR"
    [ "$output" = "8	shop	110.00" ]
    # Not old enough, another currency, another context: no reference.
    KLI_NOW=$((104 * 86400)) run cost_history_ref namespace 7 EUR
    [ -z "$output" ]
    KLI_NOW=$((108 * 86400)) run cost_history_ref namespace 7 USD
    [ -z "$output" ]
    KLI_TEST_CONTEXT=other KLI_NOW=$((108 * 86400)) run cost_history_ref namespace 7 EUR
    [ -z "$output" ]
}

@test "cost trend: change against the reference, new groups, n/a without one" {
    load_waste
    printf '8\tshop\t100.00\n8\tzero\t0.00\n' > "$BATS_TEST_TMPDIR/ref"
    run bash -c "printf 'shop\tx\tx\tx\tx\t125.00\nfresh\tx\tx\tx\tx\t10.00\nzero\tx\tx\tx\tx\t0.00\nbad\tx\tx\tx\tx\tn/a\n' | awk -v ref='$BATS_TEST_TMPDIR/ref' -v col=6 '$AWK_TREND'"
    [ "${lines[0]}" = "shop	x	x	x	x	125.00	100.00	+25" ]
    [ "${lines[1]}" = "fresh	x	x	x	x	10.00	n/a	new" ]
    [ "${lines[2]}" = "zero	x	x	x	x	0.00	0.00	+0" ]
    [ "${lines[3]}" = "bad	x	x	x	x	n/a	n/a	n/a" ]
    run bash -c "printf 'shop\tx\tx\tx\tx\t125.00\n' | awk -v ref='' -v col=6 '$AWK_TREND'"
    [ "$output" = "shop	x	x	x	x	125.00	n/a	n/a" ]
}

@test "cost --trend offline: says why there is no trend instead of inventing one" {
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES" --trend
    [ "$status" -eq 0 ]
    [[ "$output" == *"# trend: only for the whole cluster"* ]] || false
    [[ "$output" == *"GROUP	COST_MONTH	COST_BEFORE	CHANGE_PCT	CURRENCY"* ]] || false
    [[ "$output" == *"tools	164.25	n/a	n/a	EUR"* ]] || false
    # One group has no price: the total is n/a, not a partial sum.
    [[ "$output" == *"TOTAL	n/a	n/a	n/a	EUR"* ]] || false
    [ ! -e "$KLI_STATE_DIR/cost-history.tsv" ]
}

@test "update-prices --currency: the catalog is asked in that currency; a bad code is refused" {
    catalog_env
    run "$WASTE" cost --update-prices --currency eur
    [ "$status" -eq 0 ]
    grep -q 'currencyCode=EUR' "$BATS_TEST_TMPDIR/curl.log"
    ! grep -q 'currencyCode=USD' "$BATS_TEST_TMPDIR/curl.log" || false
    : > "$BATS_TEST_TMPDIR/curl.log"
    write_config 'currency=GBP'
    run "$WASTE" cost --update-prices
    grep -q 'currencyCode=GBP' "$BATS_TEST_TMPDIR/curl.log"
    : > "$BATS_TEST_TMPDIR/curl.log"
    run "$WASTE" cost --update-prices --currency 'EU R'
    [ "$status" -eq 2 ]
    [ ! -s "$BATS_TEST_TMPDIR/curl.log" ]
}

@test "cost: a configured currency that the table does not have is pointed out" {
    write_config 'currency=USD'
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES"
    [[ "$output" == *"# prices are in EUR, the configured currency is USD"* ]] || false
    write_config 'learn=off'
    run "$WASTE" cost --plain --from-dir "$CAP" --pricing "$PRICES"
    [[ "$output" != *"configured currency"* ]] || false
}
