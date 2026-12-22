#!/usr/bin/env bash
# Write the status a GKE Gateway controller would report on the gke-gateway
# fixtures (no controller runs on kind). Idempotent; run after gke-gateway.yaml.
set -euo pipefail
# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
assert_kind_context

NS=gke-gateway
TS="2026-01-01T00:00:00Z"

cond() {
    printf '{"type":"%s","status":"%s","reason":"%s","message":"%s","lastTransitionTime":"%s","observedGeneration":1}' \
        "$1" "$2" "$3" "$4" "$TS"
}

patch_status() {
    kubectl -n "$NS" patch "$1" "$2" --subresource=status --type=merge -p "$3" >/dev/null
}

route_status() {
    local name="$1" conds="$2"
    patch_status httproutes.gateway.networking.k8s.io "$name" \
        "{\"status\":{\"parents\":[{\"parentRef\":{\"group\":\"gateway.networking.k8s.io\",\"kind\":\"Gateway\",\"name\":\"web-gw\"},\"controllerName\":\"networking.gke.io/gateway\",\"conditions\":[$conds]}]}}"
}

patch_status gateways.gateway.networking.k8s.io web-gw \
    "{\"status\":{\"addresses\":[{\"type\":\"IPAddress\",\"value\":\"203.0.113.10\"}],\"conditions\":[$(cond Accepted True Accepted ""),$(cond Programmed True Programmed "")]}}"

patch_status gateways.gateway.networking.k8s.io stuck-gw \
    "{\"status\":{\"conditions\":[$(cond Accepted True Accepted ""),$(cond Programmed False Invalid "error cause: gceSync: generic::invalid_argument")]}}"

ok="$(cond Accepted True Accepted ""),$(cond ResolvedRefs True ResolvedRefs "")"
route_status web-route "$ok"
route_status dead-route "$ok"
route_status noneg-route "$ok"
route_status broken-route \
    "$(cond Accepted True Accepted ""),$(cond ResolvedRefs False BackendNotFound "Service missing-svc not found")"

echo "GKE gateway status applied."
