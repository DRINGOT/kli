#!/usr/bin/env bats
# Application view (kli-app) against the kind test cluster. Shared fixtures are
# read-only; everything else lives in the t-app namespace created here.

load ../lib/helpers

NS="t-app"
APP="$KLI_ROOT/libexec/kli-app"
T=$'\t'
SECRET_VALUE="s3cr3t-do-not-print"

kind_ready() {
    command -v kubectl >/dev/null && assert_kind_context 2>/dev/null && \
        kubectl get ns default --request-timeout=5s >/dev/null 2>&1
}

setup_file() {
    kind_ready || return 0
    # A previous run may still be deleting the namespace.
    kubectl wait --for=delete "namespace/$NS" --timeout=180s >/dev/null 2>&1 || true
    kubectl apply -f - >/dev/null <<EOF
apiVersion: v1
kind: Namespace
metadata: {name: $NS}
---
apiVersion: v1
kind: ConfigMap
metadata: {name: shop-config, namespace: $NS}
data: {MODE: test}
---
apiVersion: v1
kind: Secret
metadata: {name: shop-secret, namespace: $NS}
stringData: {password: $SECRET_VALUE}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: shop, namespace: $NS}
spec:
  replicas: 2
  selector: {matchLabels: {app: shop}}
  template:
    metadata: {labels: {app: shop, tier: web}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: app
          image: registry.k8s.io/pause:3.9
          envFrom:
            - configMapRef: {name: shop-config}
          env:
            - name: PASSWORD
              valueFrom: {secretKeyRef: {name: shop-secret, key: password}}
          volumeMounts: [{name: extra, mountPath: /extra}]
      volumes:
        # Optional, so the pods start although the ConfigMap does not exist.
        - name: extra
          configMap: {name: shop-missing, optional: true}
---
apiVersion: v1
kind: Service
metadata: {name: shop, namespace: $NS}
spec:
  selector: {app: shop}
  ports: [{port: 80, targetPort: 8080}]
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: {name: shop, namespace: $NS}
spec:
  rules:
    - host: shop.example.test
      http:
        paths:
          - path: /
            pathType: Prefix
            backend: {service: {name: shop, port: {number: 80}}}
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata: {name: shop, namespace: $NS}
spec:
  minAvailable: 1
  selector: {matchLabels: {app: shop}}
---
# Unrelated application in the same namespace: must never show up.
apiVersion: v1
kind: ConfigMap
metadata: {name: other-config, namespace: $NS}
data: {MODE: other}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: other, namespace: $NS}
spec:
  replicas: 1
  selector: {matchLabels: {app: other}}
  template:
    metadata: {labels: {app: other, tier: web}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: app
          image: registry.k8s.io/pause:3.9
          envFrom:
            - configMapRef: {name: other-config}
---
apiVersion: v1
kind: Service
metadata: {name: other, namespace: $NS}
spec:
  selector: {app: other}
  ports: [{port: 80}]
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata: {name: other, namespace: $NS}
spec:
  defaultBackend: {service: {name: other, port: {number: 80}}}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: shared, namespace: $NS}
spec:
  accessModes: [ReadWriteOnce]
  resources: {requests: {storage: 16Mi}}
---
apiVersion: apps/v1
kind: StatefulSet
metadata: {name: db, namespace: $NS}
spec:
  serviceName: db
  replicas: 1
  selector:
    matchLabels: {app: db}
    matchExpressions:
      - {key: tier, operator: In, values: [data]}
  template:
    metadata: {labels: {app: db, tier: data}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: db
          image: registry.k8s.io/pause:3.9
          volumeMounts:
            - {name: data, mountPath: /data}
            - {name: shared, mountPath: /shared}
            - {name: gone, mountPath: /gone}
      volumes:
        - name: shared
          persistentVolumeClaim: {claimName: shared}
        - name: gone
          persistentVolumeClaim: {claimName: no-such-claim}
  volumeClaimTemplates:
    - metadata: {name: data}
      spec:
        accessModes: [ReadWriteOnce]
        resources: {requests: {storage: 16Mi}}
EOF
    if kubectl get crd rollouts.argoproj.io >/dev/null 2>&1; then
        kubectl apply -f - >/dev/null <<EOF
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata: {name: front, namespace: $NS}
spec:
  replicas: 1
  selector: {matchLabels: {app: front}}
  strategy:
    canary:
      stableService: front-stable
      canaryService: front-canary
  template:
    metadata: {labels: {app: front}}
    spec:
      containers:
        - name: app
          image: registry.k8s.io/pause:3.9
---
# Selects nothing of the Rollout by labels: only the strategy names it.
apiVersion: v1
kind: Service
metadata: {name: front-stable, namespace: $NS}
spec:
  selector: {role: stable}
  ports: [{port: 80}]
EOF
    fi
    kubectl -n "$NS" rollout status deployment/shop --timeout=120s >/dev/null
    kubectl -n "$NS" rollout status deployment/other --timeout=120s >/dev/null
    # The claim of the volumeClaimTemplate is created by the controller.
    local i=0
    until kubectl -n "$NS" get pvc data-db-0 >/dev/null 2>&1; do
        i=$((i + 1)); (( i >= 60 )) && break
        sleep 1
    done
}

teardown_file() {
    kind_ready || return 0
    kubectl delete namespace "$NS" --wait=false >/dev/null 2>&1 || true
}

setup() { setup_kli_env; }

# has_row ROLE KIND NAME: an exact row prefix in $output.
has_row() {
    printf '%s\n' "$output" | grep -q "^$1$T$2$T$3$T"
}

# row_field ROLE KIND NAME FIELD_NUMBER
row_field() {
    printf '%s\n' "$output" | awk -F'\t' -v r="$1" -v k="$2" -v n="$3" -v f="$4" '$1==r && $2==k && $3==n {print $f}'
}

shop_pod() {
    kubectl get pods -n "$NS" -l app=shop --field-selector=status.phase=Running -o name | head -n 1 | sed 's|^pod/||'
}

# --- unit ---
@test "app: kinds accept singular, plural and short forms" {
    KLI_SOURCE_ONLY=1 source "$APP"
    [ "$(app_kind deploy)" = "Deployment" ]
    [ "$(app_kind Deployments)" = "Deployment" ]
    [ "$(app_kind deployments.apps)" = "Deployment" ]
    [ "$(app_kind sts)" = "StatefulSet" ]
    [ "$(app_kind ds)" = "DaemonSet" ]
    [ "$(app_kind rollouts.argoproj.io)" = "Rollout" ]
    [ "$(app_kind po)" = "Pod" ]
    [ "$(app_kind svc)" = "Service" ]
    [ -z "$(app_kind cronjob)" ]
    [ "$(app_resource Service)" = "services" ]
    [ "$(app_resource Ingress)" = "ingresses" ]
    [ "$(app_resource HTTPRoute)" = "httproutes.gateway.networking.k8s.io" ]
}

@test "app: --help prints usage, bad arguments give one line" {
    run "$APP" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: kli-app <kind>/<name>"* ]] || false
    run "$APP" --plain
    [ "$status" -eq 2 ]
    [ "${#lines[@]}" -eq 1 ]
    run "$APP" cronjob/x --plain
    [ "$status" -eq 2 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"unsupported kind"* ]] || false
}

@test "app: without jq, one clear line and exit 1" {
    KLI_NO_JQ=1 run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"jq is required"* ]] || false
}

# --- the t-app application ---
@test "app: every related object of a Deployment is listed under its role" {
    require_kind
    run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# app of $NS/deployments/shop on kind-kli-test" ]
    [ "${lines[1]}" = "ROLE${T}KIND${T}NAME${T}STATUS${T}DETAIL" ]
    has_row WORKLOAD Deployment shop
    [ "$(row_field WORKLOAD Deployment shop 4)" = "2/2" ]
    [ "$(printf '%s\n' "$output" | grep -c "^PODS${T}Pod${T}shop-")" -eq 2 ]
    printf '%s\n' "$output" | grep -q "^PODS${T}Pod${T}shop-[a-z0-9-]*${T}Running${T}ready 1/1, restarts 0"
    has_row SERVICE Service shop
    [ "$(row_field SERVICE Service shop 4)" = "ClusterIP" ]
    [[ "$(row_field SERVICE Service shop 5)" == *"80/TCP→8080"* ]] || false
    has_row INGRESS Ingress shop
    [[ "$(row_field INGRESS Ingress shop 5)" == *"shop.example.test"* ]] || false
    has_row PDB PodDisruptionBudget shop
    [[ "$(row_field PDB PodDisruptionBudget shop 5)" == *"minAvailable 1"* ]] || false
    [ "$(row_field CONFIG ConfigMap shop-config 4)" = "OK" ]
    [[ "$(row_field CONFIG ConfigMap shop-config 5)" == "envFrom"* ]] || false
    [ "$(row_field CONFIG Secret shop-secret 4)" = "OK" ]
    [ "$(row_field ACCOUNT ServiceAccount default 4)" = "OK" ]
}

@test "app: rows are grouped in the documented role order" {
    require_kind
    run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    local order
    order=$(printf '%s\n' "$output" | awk -F'\t' 'NR > 2 && $1 != prev { printf "%s ", $1; prev = $1 }')
    [ "$order" = "WORKLOAD PODS SERVICE INGRESS PDB CONFIG ACCOUNT " ]
}

@test "app: a referenced ConfigMap that does not exist is reported MISSING" {
    require_kind
    run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$(row_field CONFIG ConfigMap shop-missing 4)" = "MISSING" ]
    [[ "$(row_field CONFIG ConfigMap shop-missing 5)" == "volume (optional)" ]] || false
    [ "$(printf '%s\n' "$output" | grep -c "${T}MISSING${T}")" -eq 1 ]
}

@test "app: objects of another application in the namespace do not appear" {
    require_kind
    run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | awk -F'\t' '$3 ~ /^(other|db|front|shared)/ {f=1} END {exit !f}' || false
    # And the other way round.
    run "$APP" deployment/other -n "$NS" --plain
    [ "$status" -eq 0 ]
    has_row SERVICE Service other
    has_row INGRESS Ingress other
    [ "$(row_field CONFIG ConfigMap other-config 4)" = "OK" ]
    ! printf '%s\n' "$output" | awk -F'\t' '$3 ~ /^shop/ {f=1} END {exit !f}' || false
}

@test "app: Secret data is never printed nor requested" {
    require_kind
    local real log="$BATS_TEST_TMPDIR/kubectl.log"
    real=$(command -v kubectl)
    PATH="$KLI_ROOT/tests/stubs/kubectl-count:$PATH" KUBECTL_REAL="$real" KUBECTL_COUNT_LOG="$log" \
        run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    has_row CONFIG Secret shop-secret
    [[ "$output" != *"$SECRET_VALUE"* ]] || false
    [[ "$output" != *"$(printf '%s' "$SECRET_VALUE" | openssl base64 -A)"* ]] || false
    # Secrets are only ever asked through the names-only jsonpath.
    [ "$(grep -c 'secrets' "$log")" -eq 1 ]
    ! grep 'secrets' "$log" | grep -q -E -e '-o (json|yaml)( |$)' -e '\.data' || false
}

@test "app: at most 3 kubectl calls, on a cold cache" {
    require_kind
    local real log="$BATS_TEST_TMPDIR/kubectl.log"
    real=$(command -v kubectl)
    PATH="$KLI_ROOT/tests/stubs/kubectl-count:$PATH" KUBECTL_REAL="$real" KUBECTL_COUNT_LOG="$log" \
        run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$(grep -c . "$log")" -le 3 ]
    # Second run: the CRD probe is cached.
    : > "$log"
    PATH="$KLI_ROOT/tests/stubs/kubectl-count:$PATH" KUBECTL_REAL="$real" KUBECTL_COUNT_LOG="$log" \
        run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$(grep -c . "$log")" -le 2 ]
}

@test "app: starting from a pod or from the Service gives the same application" {
    require_kind
    local pod ref
    pod=$(shop_pod)
    [ -n "$pod" ]
    ref=$("$APP" deployment/shop -n "$NS" --plain)
    [[ "$ref" == *"WORKLOAD${T}Deployment${T}shop${T}"* ]] || false
    run "$APP" "pod/$pod" -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$output" = "$ref" ]
    run "$APP" service/shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$output" = "$ref" ]
    # "kind name" as two words, short form.
    run "$APP" svc shop -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "$output" = "$ref" ]
}

@test "app: StatefulSet storage: template claims, volume claims, a missing claim" {
    require_kind
    run "$APP" sts/db -n "$NS" --plain
    [ "$status" -eq 0 ]
    has_row WORKLOAD StatefulSet db
    has_row STORAGE PersistentVolumeClaim data-db-0
    has_row STORAGE PersistentVolumeClaim shared
    [[ "$(row_field STORAGE PersistentVolumeClaim shared 5)" == "16Mi"* ]] || false
    [ "$(row_field STORAGE PersistentVolumeClaim no-such-claim 4)" = "MISSING" ]
    # matchExpressions are not evaluated: said once, on the workload row.
    [ "$(printf '%s\n' "$output" | grep -c 'matchExpressions: not supported')" -eq 1 ]
    [[ "$(row_field WORKLOAD StatefulSet db 5)" == *"matchExpressions: not supported"* ]] || false
}

@test "app: a Rollout brings the Services named in its strategy, missing ones flagged" {
    require_kind
    kubectl get crd rollouts.argoproj.io >/dev/null 2>&1 || skip "Argo Rollouts CRD not installed"
    run "$APP" rollout/front -n "$NS" --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# app of $NS/rollouts/front on kind-kli-test" ]
    has_row WORKLOAD Rollout front
    has_row SERVICE Service front-stable
    [ "$(row_field SERVICE Service front-canary 4)" = "MISSING" ]
    # The Service finds its Rollout back through the strategy.
    run "$APP" svc/front-stable -n "$NS" --plain
    [ "$status" -eq 0 ]
    has_row WORKLOAD Rollout front
}

# --- shared fixtures ---
@test "app: the HPA appears for hpa/web" {
    require_kind
    run "$APP" deployment/web -n hpa --plain
    [ "$status" -eq 0 ]
    has_row HPA HorizontalPodAutoscaler web
    [[ "$(row_field HPA HorizontalPodAutoscaler web 5)" == "min 2, max 5"* ]] || false
}

@test "app: HTTPRoutes appear for a workload of gke-gateway, unrelated routes do not" {
    require_kind
    kubectl get crd httproutes.gateway.networking.k8s.io >/dev/null 2>&1 || skip "Gateway API CRDs not installed"
    run "$APP" deployment/web -n gke-gateway --plain
    [ "$status" -eq 0 ]
    has_row SERVICE Service web-svc
    has_row SERVICE Service noneg-svc
    has_row HTTPROUTE HTTPRoute web-route
    has_row HTTPROUTE HTTPRoute noneg-route
    [[ "$(row_field HTTPROUTE HTTPRoute web-route 5)" == *"gateway: web-gw"* ]] || false
    ! printf '%s\n' "$output" | grep -q -e 'dead-svc' -e 'dead-route' -e 'broken-route' || false
}

@test "app: the PDB appears for pdb/guarded, the Rollout fixture resolves" {
    require_kind
    run "$APP" deployment/guarded -n pdb --plain
    [ "$status" -eq 0 ]
    has_row PDB PodDisruptionBudget guarded
    kubectl get crd rollouts.argoproj.io >/dev/null 2>&1 || skip "Argo Rollouts CRD not installed"
    run "$APP" rollouts/canary-demo -n rollouts --plain
    [ "$status" -eq 0 ]
    [ "$(row_field WORKLOAD Rollout canary-demo 4)" = "0/2" ]
}

@test "app: a bare pod is its own root and lists its claim" {
    require_kind
    run "$APP" pod/uses-data -n pvc-pending --plain
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "# app of pvc-pending/pods/uses-data on kind-kli-test" ]
    has_row WORKLOAD Pod uses-data
    [[ "$(row_field WORKLOAD Pod uses-data 5)" == *"bare pod"* ]] || false
    has_row STORAGE PersistentVolumeClaim data
    ! printf '%s\n' "$output" | grep -q "^PODS${T}" || false
}

# --- failures ---
@test "app: unknown root gives one line and exit 1" {
    require_kind
    run "$APP" deployment/no-such-app -n "$NS" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == "kli-app: deployments/no-such-app not found in namespace $NS"* ]] || false
    run "$APP" deployment/shop -n no-such-namespace --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
}

@test "app: a Service that selects no workload gives one line and exit 1" {
    require_kind
    run "$APP" service/dead-svc -n gke-gateway --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == *"selects no workload"* ]] || false
}

@test "app: unreachable cluster gives one line and exit 1" {
    command -v kubectl >/dev/null || skip "kubectl not installed"
    # A kubeconfig that points at a closed local port: nothing real is contacted.
    cat > "$BATS_TEST_TMPDIR/kubeconfig" <<'EOF'
apiVersion: v1
kind: Config
current-context: nowhere
clusters:
  - name: nowhere
    cluster: {server: "https://127.0.0.1:1"}
contexts:
  - name: nowhere
    context: {cluster: nowhere, user: nobody}
users:
  - name: nobody
    user: {}
EOF
    KUBECONFIG="$BATS_TEST_TMPDIR/kubeconfig" run "$APP" deployment/shop -n "$NS" --plain
    [ "$status" -eq 1 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ "$output" == "kli-app: cluster unreachable (context: nowhere)." ]] || false
}

# --- interactive ---
@test "app: the screen lists the same rows, with the preview and the direct keys" {
    require_kind
    use_fzf_fake
    run bash -c "'$APP' deployment/shop -n '$NS' --tui < /dev/null"
    [ "$status" -eq 0 ]
    local rows="$FZF_FAKE_DIR/call-1.stdin" args="$FZF_FAKE_DIR/call-1.args"
    strip_ansi < "$rows" | grep -q -E '^  WORKLOAD +Deployment +shop +2/2'
    strip_ansi < "$rows" | grep -q -E '^  SERVICE +Service +shop +ClusterIP'
    strip_ansi < "$rows" | grep -q -E '^  CONFIG +ConfigMap +shop-missing +MISSING'
    # MISSING is red, the role column is coloured.
    grep -q $'\033\\[1;31mMISSING' "$rows"
    grep -q $'\033\\[36mWORKLOAD' "$rows"
    grep -q -- "--header-label= APPLICATION — $NS/deployments/shop " "$args"
    grep -q "kli-app -n $NS --preview {2} {3} {4}" "$args"
    grep -q "reload(bash .*kli-app deployment/shop -n $NS --list)" "$args"
    grep -q -- '--expect=ctrl-l,ctrl-d,ctrl-x,ctrl-y,ctrl-s' "$args"
    grep -q 'ROLE  *KIND  *NAME  *STATUS  *DETAIL' "$args"
}

@test "app: the preview goes through kli-engine for the row's kind" {
    require_kind
    run "$APP" -n "$NS" --preview Service shop ClusterIP
    [ "$status" -eq 0 ]
    [[ "$output" == *"Details: services/shop"* ]] || false
    [[ "$output" == *"Selector"* ]] || false
    # A Pod row gets the pod preview of the engine (recent logs first).
    run "$APP" -n "$NS" --preview Pod "$(shop_pod)" Running
    [[ "$output" == *"Recent Logs"* ]] || false
    # ctrl+r re-reads the application as formatted rows.
    run "$APP" deployment/shop -n "$NS" --list
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | strip_ansi | grep -q -E '^  INGRESS +Ingress +shop '
    run "$APP" -n "$NS" --preview ConfigMap shop-missing MISSING
    [ "$status" -eq 0 ]
    [[ "$output" == *"does not exist"* ]] || false
}

@test "app: enter on a Service row opens its action menu in kli, esc comes back" {
    require_kind
    use_fzf_fake
    fzf_answer '\n  SERVICE    Service                  shop                  ClusterIP     10.96.0.1 80/TCP'
    run bash -c "'$APP' deployment/shop -n '$NS' --tui < /dev/null"
    # Second screen: the action menu of kli for that object.
    grep -q -- " services · shop · ns: $NS " "$FZF_FAKE_DIR/call-2.args"
    grep -q '^describe' "$FZF_FAKE_DIR/call-2.stdin"
    # esc there follows the back link: kli-app runs again with the same arguments.
    [[ "$output" == *"# app of $NS/deployments/shop on kind-kli-test"* ]] || false
}

@test "app: enter on a MISSING row opens nothing and comes back to the list" {
    require_kind
    use_fzf_fake
    fzf_answer '\n  CONFIG     ConfigMap                shop-missing          MISSING       volume (optional)'
    run bash -c "'$APP' deployment/shop -n '$NS' --tui < /dev/null"
    [[ "$output" == *"referenced but does not exist"* ]] || false
    [ ! -e "$FZF_FAKE_DIR/call-2.args" ]
}

@test "app: a direct key runs the action on the object of the row" {
    require_kind
    use_fzf_fake
    fzf_answer 'ctrl-y\n  INGRESS    Ingress                  shop                  -             hosts: shop.example.test'
    run bash -c "'$APP' deployment/shop -n '$NS' --tui < /dev/null"
    grep -q "${T}kubectl get ingresses shop -n $NS -o yaml" "$KLI_STATE_DIR/audit.log"
}
