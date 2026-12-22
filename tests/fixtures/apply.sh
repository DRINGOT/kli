#!/usr/bin/env bash
# Apply all fixtures to the kind test cluster. Idempotent.
set -euo pipefail
# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
assert_kind_context
HERE="$KLI_ROOT/tests/fixtures"

kubectl apply -f "$HERE" >/dev/null
# No controller runs on kind: Gateway/HTTPRoute status is written by hand.
"$HERE/gke-status.sh" >/dev/null

# cert-expiring: generated here because the expiry must be relative to now.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gen_cert() {
    openssl req -x509 -newkey rsa:2048 -nodes -days "$2" -subj "/CN=$1" \
        -keyout "$tmp/$1.key" -out "$tmp/$1.crt" >/dev/null 2>&1
    kubectl -n cert-expiring create secret tls "$1" --cert="$tmp/$1.crt" --key="$tmp/$1.key" \
        --dry-run=client -o yaml | kubectl apply -f - >/dev/null
}
kubectl create namespace cert-expiring --dry-run=client -o yaml | kubectl apply -f - >/dev/null
gen_cert expiring-soon 5
gen_cert healthy 365

echo "Fixtures applied."
