#!/usr/bin/env bash
# Run a command against the kind test cluster only.
# Usage: tests/kind/with.sh kubectl get pods -A
set -euo pipefail
# shellcheck source=tests/lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
assert_kind_context
exec "$@"
