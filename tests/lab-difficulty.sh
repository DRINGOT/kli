#!/usr/bin/env bash
# Measure how hard each built-in lab is, from its solution.md, and compare
# with the difficulty= its author picked. A cross-check for review, not a
# rating: a mismatch means "reread this scenario", not "the label is wrong".
#
# Usage: tests/lab-difficulty.sh [--mismatch] [LABS_DIR]
#
# Signals read from solution.md:
#   look    kubectl commands shown to find the fault (indented lines)
#   deep    among them, those past get/describe: -o yaml|json|jsonpath,
#           logs, exec, auth can-i, api-resources, explain, endpointslices,
#           --show-labels, events, top (the fault is not on the status line)
#   kinds   object types those commands look at
#   fields  values the fix writes: leaves of each patch (JSON-patch op and
#           path not counted), 1 per set/scale/label/taint..., the spec
#           lines of a manifest written from scratch
#   steps   mutating commands of the fix (order matters past one)
# and one measured on the lab cluster by tests/lab-symptoms.sh:
#   symptom named 0 | empty 1 | crash 3 | silent 5 (unknown: 2)
# score = look + 2*deep + kinds + fields + 2*(steps - 1) + symptom
# Levels: easy <= 6 < medium <= 9 < hard (fitted on the 102 built-in labs:
# best agreement with the fewest easy<->hard gaps).
set -euo pipefail

MISMATCH=0
if [[ "${1:-}" == "--mismatch" ]]; then MISMATCH=1; shift; fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DIR="${1:-$ROOT/share/labs}"
SYMPTOMS="${SYMPTOMS:-$ROOT/tests/unit/data/learn/lab-symptoms.tsv}"

measure() {
    awk '
    function kind_of(line,   n, w, i, verb) {
        n = split(line, w, /[ \t]+/)
        for (i = 1; i <= n; i++) {
            if (w[i] == "get" || w[i] == "describe") {
                verb = w[i]
                i++
                while (i <= n && (w[i] ~ /^-/ || w[i] == "")) {
                    if (w[i] == "-n" || w[i] == "-l" || w[i] == "-o" || w[i] == "-c" || w[i] == "--context") i++
                    i++
                }
                if (i <= n) { sub(/\/.*/, "", w[i]); return tolower(w[i]) }
            }
        }
        return ""
    }
    function canon(k) {
        if (k ~ /^(po|pod|pods)$/) return "pod"
        if (k ~ /^(deploy|deployment|deployments|deployments\.apps)$/) return "deployment"
        if (k ~ /^(svc|service|services)$/) return "service"
        if (k ~ /^(rs|replicaset|replicasets)$/) return "replicaset"
        if (k ~ /^(cm|configmap|configmaps)$/) return "configmap"
        if (k ~ /^(ep|endpoints|endpointslices?)$/) return "endpoints"
        if (k ~ /^(sts|statefulsets?)$/) return "statefulset"
        if (k ~ /^(ds|daemonsets?)$/) return "daemonset"
        if (k ~ /^(no|nodes?)$/) return "node"
        if (k ~ /^(pvc|persistentvolumeclaims?)$/) return "pvc"
        if (k ~ /^(pv|persistentvolumes?)$/) return "pv"
        if (k ~ /^(sa|serviceaccounts?)$/) return "serviceaccount"
        if (k ~ /^(ev|events?)$/) return "event"
        sub(/s$/, "", k); return k
    }
    # Leaf values of a JSON text: a key or array element whose value is not
    # an object or a list of objects. A list of scalars counts once.
    function leaves(p,   i, c, n, prev, instr, esc) {
        n = 0; prev = ""; instr = 0
        for (i = 1; i <= length(p); i++) {
            c = substr(p, i, 1)
            if (instr) { if (c == "\\") i++; else if (c == "\"") instr = 0; continue }
            if (c == " ") continue
            if (prev == ":" && c != "{" && c != "[") n++
            if (prev == ":" && c == "[" && substr(p, i + 1, 1) != "{") n++
            if (c == "\"") instr = 1
            prev = c
        }
        return n
    }
    /^```bash/ { infix = 1; next }
    /^```/     { infix = 0; next }
    infix && heredoc != "" {
        if ($0 == heredoc) heredoc = ""
        else if (inspec && $0 ~ /^[ \t-]+[A-Za-z][A-Za-z0-9]*: *[^ {]/) fields++
        else if (inspec && $0 ~ /: *\{.*:/) fields += gsub(/:/, ":")
        if ($0 ~ /^(spec|data|stringData|rules|subjects|roleRef):/) inspec = 1
        next
    }
    infix && /^[ \t]*kubectl / {
        line = $0
        if (line ~ /<<-?[ \t]*'\''?[A-Z]+'\''?/) {
            heredoc = line; sub(/.*<<-?[ \t]*'\''?/, "", heredoc); sub(/'\''.*/, "", heredoc); sub(/[ \t].*/, "", heredoc)
            inspec = 0
        }
        if (line ~ / (get|describe|logs|wait|top|explain|api-resources)( |$)/ || line ~ /auth can-i/ || line ~ /rollout (status|history)/) next
        steps++
        if (match(line, /-p '\''[^'\'']*'\''/)) {
            body = substr(line, RSTART + 4, RLENGTH - 5)
            f = leaves(body)
            if (line ~ /--type=json/) f -= 2 * gsub(/"op"/, "&", body)
            fields += (f < 1) ? 1 : f
        } else if (line ~ / (set|scale|label|annotate|taint|create (secret|configmap|role|rolebinding|serviceaccount))( |$)/) {
            n = gsub(/ --(from-literal|replicas|image)[= ]| [A-Za-z0-9_.-]+=[^ ]+/, "&", line)
            fields += (n < 1) ? 1 : n
        }
        next
    }
    !infix && /^    +kubectl / {
        look++
        if ($0 ~ /-o (yaml|json|jsonpath|custom-columns)|-o=?(yaml|json)|jsonpath=| logs | exec | auth can-i| api-resources| explain |endpointslices|--show-labels| top | get events| get ev /) deep++
        k = kind_of($0); if (k != "") kinds[canon(k)] = 1
    }
    END {
        nk = 0; for (k in kinds) nk++
        if (steps < 1) steps = 1
        w = (sym == "named") ? 0 : (sym == "empty") ? 1 : (sym == "crash") ? 3 : (sym == "silent") ? 5 : 2
        score = look + 2 * deep + nk + fields + 2 * (steps - 1) + w
        lvl = (score <= 6) ? "easy" : (score <= 9) ? "medium" : "hard"
        printf "%d\t%d\t%d\t%d\t%d\t%s\t%d\t%s\n", look + 0, deep + 0, nk, fields + 0, steps, (sym == "" ? "?" : sym), score, lvl
    }' sym="$2" "$1"
}

printf 'ID\tLABEL\tLOOK\tDEEP\tKINDS\tFIELDS\tSTEPS\tSYMPTOM\tSCORE\tMEASURED\n'
for d in "$DIR"/*/; do
    id=$(basename "$d")
    [[ -f "$d/solution.md" ]] || continue
    label=$(sed -n 's/^difficulty=//p' "$d/scenario.conf" 2>/dev/null | head -1)
    sym=$(awk -F'\t' -v i="$id" '$1 == i { print $2 }' "$SYMPTOMS" 2>/dev/null || true)
    row=$(measure "$d/solution.md" "$sym")
    measured=${row##*$'\t'}
    if (( MISMATCH )) && [[ "$measured" == "$label" ]]; then continue; fi
    printf '%s\t%s\t%s\n' "$id" "${label:--}" "$row"
done
