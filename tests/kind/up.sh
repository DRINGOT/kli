#!/usr/bin/env bash
# Create the kind test cluster, install metrics-server and apply fixtures.
# Usage: tests/kind/up.sh [--no-fixtures]
set -euo pipefail

# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
HERE="$KLI_ROOT/tests/kind"

METRICS_SERVER_URL="${METRICS_SERVER_URL:-https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml}"
ROLLOUTS_CRD_URL="${ROLLOUTS_CRD_URL:-https://raw.githubusercontent.com/argoproj/argo-rollouts/stable/manifests/crds/rollout-crd.yaml}"
GATEWAY_CRD_URL="${GATEWAY_CRD_URL:-https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml}"

for bin in kind kubectl docker openssl; do
    command -v "$bin" >/dev/null || { echo "missing dependency: $bin" >&2; exit 1; }
done

if ! grep -qx "$KLI_TEST_CLUSTER" < <(kind get clusters 2>/dev/null); then
    kind create cluster --name "$KLI_TEST_CLUSTER" --config "$HERE/cluster.yaml" \
        --kubeconfig "$KLI_TEST_KUBECONFIG" --wait 120s
else
    kind export kubeconfig --name "$KLI_TEST_CLUSTER" --kubeconfig "$KLI_TEST_KUBECONFIG"
fi
assert_kind_context

# kind kubelets serve self-signed certs.
kubectl apply -f "$METRICS_SERVER_URL" >/dev/null
kubectl -n kube-system patch deployment metrics-server --type=json \
    -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' >/dev/null

# CRDs only: no controllers are installed.
kubectl apply --server-side -f "$ROLLOUTS_CRD_URL" >/dev/null
kubectl apply --server-side -f "$GATEWAY_CRD_URL" >/dev/null

[[ "${1:-}" == "--no-fixtures" ]] && exit 0
"$KLI_ROOT/tests/fixtures/apply.sh"

kubectl -n kube-system rollout status deployment/metrics-server --timeout=180s
echo "Cluster ready. Use it with: export KUBECONFIG=$KLI_TEST_KUBECONFIG"
