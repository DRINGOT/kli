#!/usr/bin/env bash
# Shared test environment. Sourced by kind scripts and bats helpers.
# Tests use an isolated kubeconfig so they can never reach a real cluster.

KLI_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KLI_TEST_CLUSTER="${KLI_TEST_CLUSTER:-kli-test}"
KLI_TEST_KUBECONFIG="${KLI_TEST_KUBECONFIG:-$KLI_ROOT/tests/.kubeconfig}"
export KLI_ROOT KLI_TEST_CLUSTER KLI_TEST_KUBECONFIG
export KUBECONFIG="$KLI_TEST_KUBECONFIG"

# Hard stop unless the active context is a kind cluster.
assert_kind_context() {
    local ctx
    ctx=$(kubectl config current-context 2>/dev/null)
    if [[ ! "$ctx" =~ ^kind- ]]; then
        echo "REFUSED: current context '${ctx:-<none>}' is not a kind cluster" >&2
        return 1
    fi
}
