#!/usr/bin/env bash
# Run the test suite.
# Usage: tests/run.sh [lint|unit|integration|all]
#   integration needs the kind cluster: tests/kind/up.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

what="${1:-all}"
rc=0
run() { echo "== $*"; "$@" || rc=1; }

case "$what" in
    lint)        run tests/lint.sh ;;
    unit)        run bats tests/unit ;;
    integration) run bats tests/integration ;;
    all)
        run tests/lint.sh
        run bats tests/unit
        run bats tests/integration
        ;;
    *) echo "usage: tests/run.sh [lint|unit|integration|all]" >&2; exit 2 ;;
esac
exit "$rc"
