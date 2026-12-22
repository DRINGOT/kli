#!/usr/bin/env bash
# Lint every bash script of the repo with shellcheck (severity: warning).
# Usage: tests/lint.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

command -v shellcheck >/dev/null || { echo "shellcheck is required" >&2; exit 1; }

# The repo's own files: in a git checkout, what git does not ignore (local
# tool folders listed in .git/info/exclude stay out); elsewhere, every file.
candidates() {
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git ls-files --cached --others --exclude-standard | sed 's|^|./|'
    else
        find . -type f
    fi | grep -E '(^|/)kli[^/]*$|\.sh$|\.bash$|^\./tests/stubs/' |
        grep -vE '\.(md|json|yaml|bats)$' | sort -u
}

files=()
while IFS= read -r f; do
    case "$f" in
        ./.git/*|./tests/.kube*) continue ;;
    esac
    # Skip links (./kli points to libexec/kli) and tracked files deleted here.
    [[ -f "$f" && ! -L "$f" ]] || continue
    IFS= read -r first < "$f" || true
    if [[ "$first" =~ ^#!.*(bash|/sh) || "$f" == ./completions/kli-completion ]]; then
        files+=("$f")
    fi
done < <(candidates)

echo "shellcheck: ${#files[@]} files"
shellcheck -S warning -x -P SCRIPTDIR "${files[@]}"
