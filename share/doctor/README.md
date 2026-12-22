# kli doctor rules

`kli doctor` collects evidence about one object (pod, workload, Job or PVC),
turns it into **facts**, and matches every `*.rule` file against those facts.
Matching rules are ranked by `priority`; the best one drives the report.

Rule directories, in load order:

| Directory | Loaded when |
|---|---|
| `share/doctor/rules/*.rule` | always |
| `share/doctor/rules/gke/*.rule` | the cluster is GKE (`kli_cluster_is_gke`), or `KLI_DOCTOR_GKE=1`; `KLI_DOCTOR_GKE=0` forces them off |
| `$KLI_CONFIG_DIR/doctor/rules/*.rule` | always (your own rules) |

Check every rule with `kli-doctor --lint`.

## Rule format

Plain `key=value` lines. `#` starts a comment line. Files are parsed, never
sourced or evaluated: a rule cannot run code.

```
id=oomkilled
title=OOMKilled: the container exceeded its memory limit and was killed
priority=70
match_kind=pod|job
match_status=^(Init:)?OOMKilled$
summary=Container {container} was killed by the kernel OOM killer.
cause=The memory limit is lower than what the application really needs
cause=Memory leak, or a load spike
command=kubectl logs {pod} -n {ns} -c {container} --previous --tail=100
command=kubectl top pod {pod} -n {ns} --containers
learn_more=https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/
```

| Key | Required | Meaning |
|---|---|---|
| `id` | yes | Unique identifier, printed on the `RULE` line of `--plain` |
| `title` | yes | One-line diagnosis |
| `priority` | yes | Integer > 0. Highest wins; ties keep file order |
| `summary` | no | One or two sentences shown under the title |
| `cause` | yes, repeatable | Likely causes, most likely first |
| `command` | yes, repeatable | Next commands, most useful first |
| `learn_more` | yes | Official documentation URL (kubernetes.io or cloud.google.com) |
| `match_*` | at least one besides `match_kind` | See below |

### Match keys

Every value is a POSIX extended regular expression (`grep -E` syntax, case
sensitive, no PCRE), tested against one fact at a time. All `match_*` keys of a
rule are **ANDed**; write alternatives with `|` inside the regex, or as
separate rules.

| Key | Tested against |
|---|---|
| `match_kind` | Kind of the diagnosed object: `pod`, `job` or `pvc` (whole-word match). Filter only, never enough on its own |
| `match_status` | Status tokens: pod phase, pod `status.reason` (`Evicted`), PVC phase, and each container's waiting / terminated / last-terminated reason. Init containers are prefixed: `Init:CrashLoopBackOff`. `CrashLooping` is synthetic: a container with restarts that is caught between two back-offs |
| `match_condition` | `Type=Status:Reason` of each condition of the pod or Job, e.g. `PodScheduled=False:Unschedulable`, `Failed=True:BackoffLimitExceeded` |
| `match_message` | Status messages: pod `status.message`, condition messages (the scheduler's verdict lives there), container waiting messages |
| `match_event` | Event reason, e.g. `^FailedScheduling$` |
| `match_event_message` | Event message. With `match_event` in the same rule, both must match the **same** event |
| `match_log` | One line of the previous or current logs of the failing container |
| `match_text` | Any of: status messages, event messages, log lines, `describe.txt` lines |

### Placeholders

Usable in `title`, `summary`, `cause` and `command`:

`{pod}` `{ns}` `{container}` `{node}` `{image}` `{sa}` `{pvc}` `{storageclass}`
`{job}` `{workload}` (`deployment/name`) `{kind}` `{name}`, and on GKE contexts
`{project}` `{location}` `{cluster}`.

`{container}` is the failing container (init containers included). `{pvc}` is
the claim a pending pod waits for.

A `kubectl` command whose placeholder cannot be filled is dropped. Any other
command keeps it as `<name>` for you to fill in.

### Commands

- Only commands starting with `kubectl` can be run from the doctor screen. They
  go through the normal KLI path: printed, audited, refused in read-only mode
  when mutating. Prefer read-only commands.
- A `kubectl` command must be plain arguments: single or double quotes are
  understood, shell operators (`| ; & < > $ backtick`) are not.
- Everything else (`gcloud ...`, `docker ...`) is displayed for copy/paste and
  never executed by KLI.

## Evidence directory (`--from-dir DIR`)

Offline mode reads captured evidence instead of calling kubectl (requires
`jq`). It runs the exact same fact extraction and rule matching as the live
path, and is how each rule is tested (`tests/unit/data/doctor/<case>/`).

| File | Content | Needed |
|---|---|---|
| `pod.json` | `kubectl get pod NAME -o json` | one of pod / job / pvc |
| `job.json` | `kubectl get job NAME -o json` (with `pod.json` = its failed pod) | |
| `pvc.json` | `kubectl get pvc NAME -o json` | |
| `events.json` | `kubectl get events --field-selector involvedObject.name=NAME -o json` (a List; every item is used) | optional |
| `logs.txt` | current logs of the failing container | optional |
| `logs-previous.txt` | `kubectl logs --previous` of the failing container | optional |
| `pvcs.json` | `kubectl get pvc -n NS -o json`, to tell which claim a pending pod waits for | optional |
| `describe.txt` | `kubectl describe` output, searched by `match_text` only | optional |

The diagnosed object is the Job when `job.json` exists, else the pod, else the
PVC. `kli-doctor <kind>/<name> -n <ns> --capture DIR` writes this layout from a
live cluster and diagnoses from it.

The live path does not run `kubectl describe`: the pod and its events are read
as structured data, which carries the same information in fewer calls.
