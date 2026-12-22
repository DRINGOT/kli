# Changelog

## 1.0.1 (2026-12-22)

### Fixes

- krew: `kubectl krew install` failed. The manifest named a wrong API group (`krew.googlecontainertools.github.io` instead of `.github.com`), and the release archive held the `./kli` link, which krew cannot unpack. Release archives now leave that link out (`.gitattributes`); it stays in the repository for local runs.
- With fzf 0.66 or later, a dark bar ran down the left of every list. The gutter is blank again.

## 1.0.0 (2026-12-22)

Positioning: the Kubernetes TUI that teaches you kubectl, and operates GKE without breaking prod.

### Breaking / behaviour changes

- **fzf >= 0.59 is required** and checked at startup (was documented as 0.45, while the code already used 0.58+ options).
- Repository and install layout: scripts in `libexec/`, read-only data (doctor rules, concept cards, labs, packs, pricing tables) in `share/`, completion in `completions/`, the krew manifest in `packaging/krew/`. `./kli` at the root is a link to `libexec/kli`. Installed under `<prefix>/libexec/kli` with the same tree, `bin/kli` and `bin/kli-completion` as links. `install.sh` removes the v0.2 files it used to copy into `bin/` and the flat layout of earlier 0.3 builds.
- `edit` no longer opens `kubectl edit`: kli opens your editor on the manifest, shows `kubectl diff`, and applies with `kubectl replace` after confirmation.
- `kli nodes conditions|drain-plan|cordon|uncordon|drain` are subcommands; those words are no longer search queries.
- Title is now "Kubernetes CLI Interface".

### Security

- **Custom actions shell-quote `{name}`, `{ns}` and `{resource}`.** They were pasted bare into `bash -c`, and RBAC object names (Role, ClusterRole, bindings) may contain `;`, `$(...)` and spaces: whoever could create a Role could run a command on the machine of anyone who ran a `resource=*` action on it. Write the placeholders bare in templates, not inside quotes.
- `kli kubeconfig merge` lists, before asking, every user of the merged file that runs a local program (exec plugin, auth-provider), with its command: kubectl runs it at each call to that context.
- The audit log masks secret values that contain a space or a quote whole (`--from-literal`, `--token`, `--password`, `PASSWORD=`…); only their first word used to be masked, and a quoted `--token` value not at all.
- The state folder (`~/.local/state/kli`: audit log, caches, cluster lists, kubeconfig backups) is created 700; a folder left open (755) by an earlier build is closed on the next run.
- `kli cost --update-prices`: the file holding the gcloud access token is removed on Ctrl-C or kill, not only at the end of the download.
- CI checks the sha256 of the fzf archive before installing it.

### Labs

- 102 built-in scenarios (was 5): 35 easy, 39 medium, 28 hard, across workloads, config, storage, networking, DNS, scheduling, RBAC, security, jobs, rollouts and quotas. Hard ones combine faults or hide one behind another.
- Difficulty is measured, not only declared: `tests/lab-difficulty.sh` scores each lab from its solution (diagnosis commands, how deep they go, object types, fields to write, fix steps) and from the symptom `tests/lab-symptoms.sh` recorded on kind (named in an event, crash, nothing running, silent). A unit test fails when a label is two levels from the measure or when overall agreement drops under 60 % (now 70/102).
- `kli lab list` and the lab screen sort by difficulty (easy, medium, hard), then domain, then id; packs keep their own block, sorted the same way.

### Quiz

- **The quiz no longer runs answers.** A right answer used to be executed, and a right answer to a mutating question (scale, restart, undo, delete pod, cordon, trigger) ran after a y/N, on whatever context was current. The menu already promised "Nothing is executed". Now nothing is: kli compares, explains, and the cluster is only read to build the questions.
- Generated questions: 27 families combine a real object with a drawn option (output format, label and field selectors, sort, `--tail`, `--since`, `logs deployment/…`, `auth can-i`, `rollout status/history`, `top --sort-by`, jsonpath on pods/deployments/services/nodes, custom columns, `explain` paths, `api-resources`), on top of the 34 fixed templates. Objects of system namespaces are used only when there is nothing else; a kind of question comes back only once the others are used up.
- Levels 1-3, adaptive (two right in a row: up; wrong: down), or fixed with `--level`. `--plain` without `--level` climbs from 1 to 3 over the session. `--seed` gives the same session in both modes.
- Questions and explanations follow the interface language.
- On a terminal the quiz runs in the kli frame like every other screen, laid out like a terminal: a card at the top (one mark per question asked, the level, the score, the question in bold) and the answer typed at the bottom after `$`. A question screen, then a result screen (verdict, your answer, the expected command, why, and the breakdown when missed; on a wrong answer the parts that differ are red in your answer and green in the expected command, compared after normalization so `svc`/`services` or `-n`/`--namespace` are never marked) that waits for enter, and a score screen listing every question at the end. It used to drop to plain text, and the score vanished under the menu. Piped answers keep the line-by-line prompt.

### Kubeconfig

- `kli kubeconfig` (menu: Session › Kubeconfig): contexts with the file each comes from, current one marked, clusters and users no context uses. Rename, default namespace, delete (`--prune` also removes the cluster and user only it used), prune, merge a file (refused on any name already defined in a `KUBECONFIG` file, since the first definition would hide it), raw edit in `$EDITOR` (masked diff, kubectl must read the result, confirmation), backups and restore.
- Changes go through `kubectl config` when it has a command for them, and are audited. The file is backed up first (mode 600, the last 30 kept). Credentials never appear on screen, in the diff or in the audit log. Prod contexts need their name typed. Nothing is written in read-only mode.

### Look

- The home screen shows the KLI logo top left, with the version, above the cluster health line. Every other screen opens with the mark `KLI ›` in the top-left corner, followed by what the screen asks for; titles no longer repeat "KLI :". The logo printed before the first screen (it showed through the padding) is gone.

### Languages

- The interface is translated: English, French, Spanish, simplified Chinese, Japanese, Arabic (experimental). Chosen from `lang=` in the config, `KLI_LANG`, then the locale; anything else is English. Menus, key help, footers, the action menu, confirmations, the ArgoCD and read-only refusals, doctor headings and diagnoses (`share/i18n/<lang>/doctor/`), concept cards (`share/i18n/<lang>/concepts/`). kubectl commands, statuses, `--plain` output and the audit log stay in English.
- `kli lang [code|auto]` and Session › Language in the menu write `lang=` in the config; the menu restarts in the new language.
- Confirmations accept the language's own yes letter (`o` in French, `s` in Spanish) besides `y`; the ArgoCD safety word stays `override`.
- Catalogs are `id=text` files, parsed and never sourced. `tests/i18n-ids.sh` extracts every translatable text from the code; `tests/unit/i18n.bats` checks every catalog against it.

### Prod safety

- Prod banner and red frame when the context matches `prod_patterns` (default `*prod*,*prd*,*production*`).
- Read-only mode: `--readonly`, `KLI_READONLY=1`, or `readonly_contexts`. Mutating actions are refused with exit code 3.
- Mutations ask for confirmation; on prod you type the resource name.
- `kubectl diff` before edit, scale, rollout undo and apply.
- Prod session timeout (`prod_session_minutes`), with a "safe context" to fall back to.
- ArgoCD-managed objects are flagged; a live change needs a typed `override`.
- Audit log of every executed command (`~/.local/state/kli/audit.log`), secrets masked; `kli audit` browser.

### Health, logs, shell

- `kli health`, `kli restarts`, `kli events`: cluster overview, restart leaderboard, event timeline.
- `kli logs`: multi-pod logs per workload, container picker, previous logs, since/tail, search and export.
- `kli exec`: bash, then sh, then an ephemeral debug container. `kli debug` for distroless pods.
- `kli pf`: port-forward manager (background forwards, list, stop).

### Diagnosis

- `kli doctor`: rule-based diagnosis (26 core rules, 11 GKE rules), ranked causes, next commands, offline mode (`--from-dir`), capture (`--capture`), user rules in `~/.config/kli/doctor/rules/`.
- On a healthy cluster Doctor, Search and Certs used to print "nothing found" over the closed list and return at once, so from the menu the screen just flickered. They now show the message in the kli frame until enter or esc (`kli_notice`), only for a list produced while the screen was open (esc during loading shows nothing), and Doctor reports an unreadable cluster as an error instead of "Nothing unhealthy". The manifest generator had the same end: it now shows the file written, the next commands and the manifest itself (a Secret's values stay off the screen), or kubectl's refusal, in the frame.

### Platform

- `kli jobs`, `kli storage`, `kli certs`, `kli hpa`, `kli argo`, `kli rollouts`, `kli crd` (+ `kli crd gmp`).
- `kli nodes`: conditions, drain plan with PodDisruptionBudget check, cordon/uncordon/drain.
- Custom actions: `~/.config/kli/actions.d/*.action`.

### Cost

- `kli waste`, `kli rightsize` (YAML patch for Git, never applied), `kli idle`, `kli cost`.
- The shipped pricing table (`data/pricing/gke-europe-west4.tsv`) contains **no prices yet**: `kli cost` shows `n/a` until the table is filled in.

### GKE (needs `gcloud`, read-only)

- `kli gke detect|clusters|pools|wi|gateway|logs|spot|upgrade|ips`.
- Only `get-credentials` changes anything (your kubeconfig), and it asks first.

### Learning

- Learn mode (`--learn`, ctrl+l): explains each command before running it.
- Concept cards, YAML field explain (`get` -> `explain`), `kli gen` manifest wizard, `kli quiz`, `kli cheatsheet`.
- `kli gen` covers 24 kinds instead of 7. kubectl generates every kind it can: pod (`kubectl run`), serviceaccount, role, clusterrole, rolebinding, clusterrolebinding, namespace, quota, priorityclass, pdb, tls-secret, docker-registry. StatefulSet, DaemonSet, PVC, NetworkPolicy and HPA (autoscaling/v2) come from templates, checked with a server dry-run on kind. The picker groups kinds (workload, network, config, storage, scaling, access, cluster). TLS and registry secrets are handled like secrets: private file (recreated 0600 on --force), YAML not displayed; the registry password never reaches kubectl's command line (the .dockerconfigjson goes through a 0600 temporary file). Template kinds check the namespace, take `-- COMMAND` for StatefulSet/DaemonSet and refuse options they cannot hold. Wizard values kli refuses are shown in the frame.
- `kli lab`: break/fix scenarios on a dedicated local kind cluster; scenario packs (`packs/cka-sample`).

### Interface

- One help page for `kli --help`, `kli --info`, ctrl+h and the new Help entry at the bottom of the home menu: commands grouped by menu section with their arguments, options, keys, safety rules, file paths and requirements. In a terminal it opens in the kli frame: typing filters the entries, each entry keeps its wrapped lines together, and the text is wrapped again when the window is resized. Piped, it is plain text wrapped to the terminal width (40 columns and up).
- `kli search`: object first. One list of pods, workloads, services and jobs across namespaces, with direct keys (logs, describe, doctor, YAML, shell). First entry of the home menu.
- After an action on a chosen object, kli returns to that object's action menu instead of the list.
- `kli logs` and `kli doctor` accept Argo Rollouts.
- Home menu in titled sections; the cursor skips the titles. Learn entries are listed directly.
- The action menu of a chosen object only lists actions that fit its kind.
- `kli cost --update-prices` (ctrl+p on the cost screen): download list prices for the region from the Cloud Billing catalog. Offers to enable the API after a confirmation when it is disabled.
- Direct keys (logs, describe, doctor, YAML, shell) on the health and find lists too.
- Health, restarts, doctor and certs open at once and fill as the cluster answers; lists are kept a few seconds so coming back from an action is instant.
- Direct keys on doctor, certs, jobs, hpa and storage; `?` shows the keys on any list.
- Search also lists Ingresses, HPAs, PVCs, ConfigMaps and HTTPRoutes; `^pods` keeps one kind. "Find by Type" left the home menu (`kli find` stays).
- Autopilot pod prices are part of `--update-prices`.
- One view: describe, get, YAML, events, top and the key help open in the same frame as the lists (command in the header, type to filter the output) instead of a bare pager.
- Faster: search opens at once and fills as results arrive; `kli waste` takes one metrics sample by default (`waste_samples=1`, was 3); CRD counts and GKE cluster discovery run more calls in parallel.
- Home menu grouped by intent, with a live "what is broken" line; `kli --health-summary` for scripts and prompts.
- Wider lists (pod and context names readable), previews stack under the list on narrow terminals.
- Loading messages on slow screens; failure statuses are bold as well as red.

- `kli app <kind>/<name>`: everything behind a workload on one screen (pods, Services, Ingresses, HTTPRoutes, HPA, PDB, ConfigMaps, Secrets, PVCs, ServiceAccount); references to missing objects are marked MISSING.
- `kli changes <kind>/<name>`: one timeline of rollout revisions (with what each changed), ConfigMap and Secret updates, scaling and events.
- `kli compare <kind>/<name> --with <context>`: the same workload in two contexts, side by side. Reads only, never switches context.
- `kli secret <name>`: keys of a Secret with values masked; reveal or copy one value on demand, after the typed name on prod. Each reveal is audited, never the value.
- The four commands above are also actions in the menu of the objects they fit.
- Search: favorites (`ctrl+f`) and recently opened objects first, per context; `tab` selects several rows for one action (describe, get, logs, favorite, restart, delete pods). A batch mutation is confirmed once, by typing the object count on prod.
- `kli cost --by label:KEY` (or `cost_label` in the config), `-l key=value`, `--trend` (change against the daily snapshot kli keeps, a week back by default), `--update-prices --currency EUR` (or `currency` in the config).
- Date and time on the frame of every screen (`clock=off` to hide it).

### Fixes

- Doctor: after a suggested command's output, esc goes straight back to the report; a blank "Press any key" screen used to follow.
- Quitting kli from the home menu clears the screen: the last line a module printed (such as Doctor's "collecting status…") stayed on the terminal.
- Logs search: enter prints the marked lines on Linux too. With bash 5, resizing the terminal while the search was open made it print the terminal height instead.
- `rollout undo` shows what the rollback changes (pod template vs previous revision); it used to show "No difference".
- `kli quiz --seed` is reproducible.
- GKE: works on renamed contexts; gcloud calls retry on the cluster's project when the local quota project has the API disabled.
- `kli logs` on multi-container pods; `kli health` no longer flags every GKE node (`SysctlChanged`).
- Everyday resources come first in the resource list.
- Refresh loop of `kli top` / `kli nodes` no longer survives Ctrl+C.
- `kubectl api-resources --verb=` (unknown flag) replaced by `--verbs=`: the resource list was always falling back to the static list.
- Unreachable cluster: kli offers the context switcher and retries instead of exiting.
- `exec` falls back from bash to sh.

### Tooling

- README: animated demos of the home menu, Health, Doctor and the prod guard (`docs/kli-demo.gif`), the quiz and a lab, all recorded on the kind test clusters.
- Config file `~/.config/kli/config` (whitelisted keys, never sourced).
- bats test suite (unit + integration on kind), gcloud stub, shellcheck, GitHub Actions workflow.
- Screens updated from the outside (refresh loops, the clock) authenticate with a per-session `FZF_API_KEY`; without it any local process could send actions, `execute` included, to a running screen.
- krew manifest (`packaging/krew/kli.yaml`) and Homebrew formula template (`packaging/homebrew/kli.rb`): prepared, not published.
