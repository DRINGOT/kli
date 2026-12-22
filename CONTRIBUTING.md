# Contributing

Issues and pull requests are welcome. For a larger change, open an issue first to agree on it.

## Rules

- Bash only, compatible with bash 3.2 (macOS): no `declare -A`, `mapfile`, `${var,,}` or `local -n`.
  Quote variables.
- `shellcheck -S warning` must pass.
- No new required dependency: kubectl, fzf and curl only. jq, openssl and gcloud stay optional.
- Every action shows the real kubectl command it runs.
- User-facing strings go through `kli_t` / `kli_tv` (see `share/i18n`).
- Tests only ever run against a kind cluster, never a real one. GKE features use the fake
  `gcloud` in `tests/stubs`.

## Tests

See [Development](README.md#development) in the README. In short:

```bash
tests/run.sh lint
tests/run.sh unit
tests/kind/up.sh && KUBECONFIG=$PWD/tests/.kubeconfig tests/run.sh integration
```

CI runs the same suites on Linux and macOS, and a pull request needs them green to merge.

## Labs

A lab is a folder in `share/labs/` with `README.md`, `setup.sh`, `check.sh`, `hints.md`,
`solution.md` and `scenario.conf`. Copy an existing one; `tests/integration/lab.bats` runs
its setup, check and solution on kind.
