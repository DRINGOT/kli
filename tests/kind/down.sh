#!/usr/bin/env bash
# Delete the kind test cluster and its isolated kubeconfig.
set -euo pipefail

# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

kind delete cluster --name "$KLI_TEST_CLUSTER" --kubeconfig "$KLI_TEST_KUBECONFIG"
rm -f "$KLI_TEST_KUBECONFIG"
