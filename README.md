# kli

<p align="center"><img src="docs/banner.png" alt="kli: the Kubernetes TUI that teaches you kubectl and guards your prod. Search, doctor, prod guard, 102 labs, GKE." width="100%"></p>

[![CI](https://github.com/DRINGOT/kli/actions/workflows/ci.yml/badge.svg)](https://github.com/DRINGOT/kli/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/DRINGOT/kli)](https://github.com/DRINGOT/kli/releases/latest)
![License: GPL v3](https://img.shields.io/badge/license-GPLv3-green.svg)
![bash 3.2+](https://img.shields.io/badge/bash-3.2%2B-orange.svg)

kli is a keyboard-driven interface for Kubernetes, built on `fzf` and plain bash. Find an object,
act on it, see the exact `kubectl` command it ran, and get a diagnosis when something breaks.

![kli demo: the home menu, Cluster Health, Doctor and its suggested command, then a switch to a prod context where a delete is cancelled because the typed name does not match](docs/kli-demo.gif)

- **Safe in prod.** Red frame on prod contexts, typed confirmation, read-only mode, a diff before
  changes, ArgoCD awareness and an audit log.
- **Teaches as it works.** Every action prints the real command. Learn mode explains each flag;
  quizzes and break/fix labs run on your own cluster or on a local kind cluster.
- **GKE aware.** Works on any cluster. On GKE it adds node pools, Workload Identity checks,
  Gateway/NEG health, Cloud Logging and cost estimates from the public price list.

## Install

```bash
# Homebrew (macOS, Linux)
brew install DRINGOT/tap/kli

# kubectl plugin (krew), then run it as `kubectl kli`
kubectl krew install --manifest-url https://raw.githubusercontent.com/DRINGOT/kli/main/packaging/krew/kli.yaml

# From source
git clone https://github.com/DRINGOT/kli.git && cd kli
./install.sh                    # /usr/local/libexec/kli, linked as /usr/local/bin/kli
./install.sh --prefix ~/.local  # without sudo
```

Recent Homebrew versions ask once whether to trust the `DRINGOT/tap` tap: answer `y`.

To upgrade: `brew upgrade DRINGOT/tap/kli`, or `git pull && ./install.sh` from source. krew does not
upgrade a plugin installed from a manifest: run `kubectl krew uninstall kli`, then the install line
again. What changed in each release: [CHANGELOG.md](CHANGELOG.md).

Shell completion (bash or zsh), after Homebrew or `install.sh`:

```bash
echo 'source "$(dirname "$(command -v kli)")/kli-completion"' >> ~/.zshrc   # or ~/.bashrc
```

| Requires | Optional |
|---|---|
| `bash` ≥ 3.2 (macOS stock bash works), `kubectl`, `fzf` ≥ 0.59, `curl` | `jq` (richer output, needed by a few screens), `openssl` (certificates), `gcloud` (GKE), `kind` + `docker` (labs), Metrics Server (usage and waste) |

kli checks the `fzf` version at startup and says how to upgrade.

## Quick start

```bash
kli                 # home menu
kli search api      # find anything named *api*, in every namespace, then act on it
kli health          # everything broken, on one screen
kli doctor          # why is this workload failing?
kli --readonly      # look, don't touch
kli --learn         # explain each command before running it
kli --help          # every command, option and key on one page (also Help in the menu)
```

Press `?` on any screen for its keys. `esc` goes back, `ctrl+c` quits.

## What it does

### Find and act

| Command | |
|---|---|
| `kli search [query]` | One list of pods, workloads (Argo Rollouts included), services, ingresses, HTTPRoutes, jobs, HPAs, PVCs and ConfigMaps across namespaces. Favorites (`ctrl+f`) and recently opened objects come first; `tab` selects several rows for one action on all of them. Direct keys: `ctrl+l` logs, `ctrl+d` describe, `ctrl+x` doctor, `ctrl+y` YAML, `ctrl+s` shell |
| `kli app <kind>/<name>` | Everything behind one workload: pods, Services, Ingresses, HTTPRoutes, HPA, PDB, ConfigMaps, Secrets, PVCs, ServiceAccount. Missing references are flagged |
| `kli` | Explorer: namespace → action → resource → object |
| `kli find`, `kli ctx`, `kli ns` | Search one resource type, switch context, switch namespace |
| `kli kubeconfig` | Contexts file by file (the files of `KUBECONFIG`), unused clusters and users. Rename, set the default namespace, delete (with what only it used), merge a file, raw edit with a masked diff and validation, restore. Every change is backed up to `~/.local/state/kli/kubeconfig-backups` first; credentials are never shown or logged. Before a merge, users that run a local program (exec plugin, auth-provider) are listed with their command |
| `kli restart`, `kli cp`, `kli apply` | Rolling restart of a workload, copy files to or from a pod, apply a manifest (diff first) |
| `kli lang` | Interface language (also in the menu: Session › Language) |

After an action you come back to the same object, so describe, logs and doctor chain without re-selecting.

### Diagnose

| Command | |
|---|---|
| `kli health` | Pods not running (with the real reason), restarts, failed jobs, pending PVCs, unhealthy nodes, recent warnings |
| `kli doctor [kind/name]` | Collects status, events and previous logs, ranks likely causes, proposes the next commands. Rules are plain files: add yours in `~/.config/kli/doctor/rules/` |
| `kli changes <kind>/<name>` | What changed, newest first: rollout revisions and what each one changed, ConfigMap and Secret updates, scaling, events |
| `kli compare <kind>/<name> --with <context>` | The same workload in another context, side by side: images, replicas, resources, environment. Read-only on both sides |
| `kli logs`, `kli exec`, `kli debug`, `kli pf` | Logs of a whole workload, shells, ephemeral debug containers, port-forwards |
| `kli events`, `kli top`, `kli nodes`, `kli restarts` | Live warnings, pod usage, node usage with safe cordon/drain, restart ranking |

### Platform

| Command | |
|---|---|
| `kli jobs`, `kli hpa`, `kli storage`, `kli certs` | Jobs and CronJobs, autoscalers, PVCs, TLS certificates by days left |
| `kli secret <name>` | Keys of a Secret with values masked; reveal or copy one value on demand. Every reveal is audited, never its value |
| `kli argo`, `kli rollouts`, `kli crd` | ArgoCD applications, Argo Rollouts, a generic CRD browser |

### Cost

| Command | |
|---|---|
| `kli cost` | Monthly estimate per workload, per namespace (`--by namespace`) or per pod label (`--by label:team`). `-l key=value` narrows it down; `--trend` compares with the snapshot kli kept a week earlier |
| `kli cost --update-prices [--currency EUR]` | Downloads list prices for your region from the public Cloud Billing catalog (needs `gcloud` and `jq`) |
| `kli waste`, `kli rightsize`, `kli idle` | Requests vs usage, suggested requests as a patch for Git (never applied), unused resources |

Amounts are estimates from list prices: no discounts, cluster fee, storage, network or GPUs.
Unknown prices show as `n/a`, never as a guess.

### GKE

Enabled when the cluster is GKE and `gcloud` is authenticated. Every `gcloud` call is read-only,
except two, which ask first: `get-credentials`, and `kli cost --update-prices --enable-api`, which
enables the Cloud Billing API on the quota project.

`kli gke clusters | pools | wi | gateway | logs | spot | upgrade | ips`: cluster discovery, node
pools, Workload Identity chain check with the fix for each broken hop, Gateway and NEG health,
Cloud Logging (deleted pods included), spot preemptions, upgrades and deprecated APIs, pod IP usage.

### Learn

| Command | |
|---|---|
| `kli --learn` | Breaks each command down flag by flag before running it |
| `kli quiz` | Questions generated from your live cluster: a real object combined with a drawn option (output format, selector, field selector, sort, `--tail`, `--since`, jsonpath, custom columns, `explain`…), so sessions rarely repeat. Three levels: two right answers in a row go up, a wrong one goes down (`--level` fixes it). Equivalent forms are accepted. **Nothing is ever run**: kli only checks what you type |
| `kli lab` | 102 break/fix scenarios (35 easy, 39 medium, 28 hard; the list goes easy first, and each label is checked against a measured score) on a dedicated local kind cluster, with hints and solutions. Hard ones mix faults: two at once, one hidden behind another, RBAC apiGroups, immutable selectors, subPath, quotas that need a LimitRange. Add more with `kli lab install <path\|git-url>` |
| `kli gen`, `kli cheatsheet` | Manifest wizard for 24 kinds, from Deployment to RBAC and quotas (writes YAML, never applies), your most-used commands from the audit log |

`kli quiz`: a question built from the live cluster. Nothing is run: kli compares what you typed, and
shows what differs.

![kli quiz: a right answer, then a wrong one with the difference in red and green, then the score](docs/kli-quiz.gif)

`kli lab`: start a scenario from the menu, find the cause with Health and Doctor, fix it, check it.

![kli lab: start configmap-missing, Health and Doctor find the missing ConfigMap, kubectl creates it, kli lab check says solved](docs/kli-lab.gif)

### Languages

The interface speaks English, French, Spanish, simplified Chinese, Japanese and Arabic. kli follows
your locale (`LANG`, `LC_ALL`, `LC_MESSAGES`); force one with `kli lang fr` (Session › Language in the menu), `lang=fr` in the config, or `KLI_LANG=fr` for one run.
Menus, key help, confirmations, doctor diagnoses and concept cards are translated. kubectl commands,
resource names and statuses, `--plain` output and the audit log stay in English: they are what you
type and what scripts read. Chinese, Japanese and Arabic were machine-assisted and await a native
review; Arabic is experimental, because most terminals and fzf do not lay out right-to-left text.
Translations live in `share/i18n/<lang>/`; `tests/i18n-ids.sh` lists every text to translate.

## Prod safety

| | |
|---|---|
| **Prod guard** | Contexts matching `prod_patterns` (default `*prod*`) get a red frame and a `PROD` label on every screen |
| **Read-only** | `kli --readonly` or `readonly_contexts=`: mutating actions disappear and are refused when called directly (exit 3) |
| **Confirmation** | On prod, destructive actions require typing the resource name (the object count for batch actions) |
| **Diff first** | `edit`, `scale` and `apply` show what will change before asking; so does `rollout undo` on a Deployment (needs `jq`) |
| **ArgoCD** | A live change to a managed object warns that the next sync reverts it, and requires typing `override` |
| **Audit log** | Every command kli runs is appended to `~/.local/state/kli/audit.log`, secrets masked. `kli audit` browses it |
| **Session timeout** | Optional: after `prod_session_minutes` on prod, kli proposes switching back to `safe_context` |

## Scripting

Most screens have `--plain`: stable, uncoloured TSV with a header.

```bash
kli health --plain | awk -F'\t' '$1=="PODS"'
kli cost --plain --by label:team
kli compare deploy/api -n shop --with staging --plain
```

One action without the UI. Guards and confirmations still apply:

```bash
kli -n shop --resource deployments --instance api --action scale --replicas 3
kli --readonly -n shop --resource deployments --instance api --action delete   # refused, exit 3
```

## Configuration

`~/.config/kli/config`, plain `key=value`, parsed and never executed. Every key is documented in
[docs/examples/config](docs/examples/config).

```ini
prod_patterns=*prod*,*-live
readonly_contexts=audit-*
safe_context=staging
currency=EUR
cost_label=team
clock=on
lang=fr
```

**Custom actions**: drop `*.action` files in `~/.config/kli/actions.d/`. They appear in the action
menu of matching resources and follow the same guards as built-in actions. `{name}`, `{ns}` and
`{resource}` are shell-quoted when substituted: write them bare, not inside quotes.

```ini
name=images
description=List the container images of this workload
resource=deployments
command=kubectl get deployment {name} -n {ns} -o jsonpath={.spec.template.spec.containers[*].image}
mutating=false
```

| Path | |
|---|---|
| `~/.config/kli/` | `config`, `actions.d/`, `doctor/rules/`, `pricing/` overrides, `favorites` |
| `~/.local/state/kli/` | `audit.log`, downloaded prices, cost history, recent objects, short-lived caches, lab cluster. Private (mode 700) |

`XDG_CONFIG_HOME` and `XDG_STATE_HOME` are honored.

## Repository layout

```
kli             launcher (link to libexec/kli)
libexec/        one bash script per module; kli-ui and kli-lib are the shared libraries
share/          read-only data: doctor rules, concept cards, labs, scenario packs, pricing tables
completions/    bash and zsh completion
packaging/      Homebrew formula and krew manifest
tests/          shellcheck, bats unit tests, integration tests against kind
docs/           annotated configuration examples, demo GIFs, social preview
```

## Development

```bash
tests/kind/up.sh                    # kind cluster "kli-test" + metrics-server + fixtures
export KUBECONFIG=$PWD/tests/.kubeconfig
tests/run.sh lint                   # shellcheck, severity warning
tests/run.sh unit                   # bats, no cluster needed
tests/run.sh integration            # bats against kind
tests/fixtures/apply.sh             # refresh the fixtures, e.g. the 5-day certificate on a cluster older than that
tests/kind/down.sh
unset KUBECONFIG                    # back to your own clusters
```

The test cluster has its own kubeconfig: your `~/.kube/config` is never touched. GKE features
are tested against a fake `gcloud` (`tests/stubs/gcloud`) serving recorded JSON. Code must stay
bash 3.2 compatible and pass `shellcheck -S warning`.

Issues and pull requests are welcome: [CONTRIBUTING.md](CONTRIBUTING.md) has the rules and how to add
a lab. Report a security issue privately, as [SECURITY.md](SECURITY.md) explains.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `fzf ... is too old` | `brew upgrade fzf`, or a release from https://github.com/junegunn/fzf/releases |
| No metrics | Install [Metrics Server](https://github.com/kubernetes-sigs/metrics-server) |
| Only `kind-kli-test` in the contexts | `KUBECONFIG` still points at the test cluster: `unset KUBECONFIG` |
| No GKE entry in the home menu | `gcloud auth list` must show an active account, and the cluster must be GKE |
| A mutating action is missing | The context is read-only (`--readonly` or `readonly_contexts`) |
| `kli cost` shows `n/a` | No price for the region yet: `kli cost --update-prices` |
| `brew` ignores the tap or asks to trust it | Answer `y`, or run `brew trust DRINGOT/tap` |
| Something else | `kli --version` and `fzf --version` in a [bug report](https://github.com/DRINGOT/kli/issues/new/choose) |

## License

[GPL-3.0](LICENSE) © Donovan Ringot
