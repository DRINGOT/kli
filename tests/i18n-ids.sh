#!/usr/bin/env bash
# Every translatable text of the interface, as "id<TAB>English text".
# Source of truth for translators and for the catalog tests:
#   tests/i18n-ids.sh > /tmp/en.tsv
# Texts come from: kli_t / kli_tv calls, the home menu table, the action menu
# of `kli`, and the quiz templates and generated families of `kli-quiz`. Doctor rules and concept cards are files of their
# own (share/doctor/rules, share/concepts) and are not listed here.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

{
    # kli_t ID 'text' | kli_t ID "text" | kli_t ID word ; kli_tv VAR ID ...
    grep -h -o -E "kli_tv? +([A-Za-z_][A-Za-z0-9_]* +)?[a-z][a-z0-9_.-]*\.[a-z0-9_.-]+ +(\"[^\"]*\"|'[^']*'|[A-Za-z?:]+)" libexec/* |
        sed -E "s/^kli_tv? +//; s/^[A-Za-z_][A-Za-z0-9_]* +([a-z][a-z0-9_.-]*\.)/\\1/" |
        awk '{
            id = $1; t = $0; sub(/^[^ ]+ +/, "", t)
            q = substr(t, 1, 1)
            if (q == "\"" || q == "\047") t = substr(t, 2, length(t) - 2)
            printf "%s\t%s\n", id, t
        }'

    # Home menu: label|target|preview|group|desc|id
    awk '/^kli_home_entries\(\) \{/ { on = 1; next } on && /^EOF$/ { exit } on && NR > 1 && index($0, "|")' libexec/kli |
        grep -v "cat <<'EOF'" | awk -F'|' '{
            n = split(tolower($1), w, " "); name = ""
            for (i = 1; i <= n; i++) {
                x = w[i]
                if (x == "gke") x = "GKE"; else if (x != "&" && x != "by") x = toupper(substr(x, 1, 1)) substr(x, 2)
                name = name (i > 1 ? " " : "") x
            }
            printf "home.%s.name\t%s\n", $6, name
            printf "home.%s.preview\t%s\n", $6, $3
            printf "home.%s.desc\t%s\n", $6, $5
            if (!($4 in seen)) { seen[$4] = 1; printf "home.section.%s\t%s\n", $4, $4 }
        }'

    # Action menu: "verb" "description" pairs of the VERBS table.
    awk '/VERBS=\$\(printf "%-14s  %s\\n"/ { on = 1; next } on { print } on && /\)$/ { exit }' libexec/kli |
        grep -o -E '"[a-z-]+" +"[^"]+"' | sed -E 's/^"([a-z-]+)" +"(.*)"$/action.\1\t\2/'

    # Quiz: fixed templates (question, why) and generated families (question,
    # why, the label of each choice).
    awk '/^quiz_templates\(\) \{/ { on = 1; next } on && /^EOF$/ { exit } on && index($0, "|")' libexec/kli-quiz |
        awk -F'|' '{ printf "quiz.%s.q\t%s\nquiz.%s.why\t%s\n", $1, $4, $1, $6 }'
    awk '/^quiz_families\(\) \{/ { on = 1; next } on && /^EOF$/ { exit } on && index($0, "|")' libexec/kli-quiz |
        awk -F'|' '{
            printf "quiz.%s.q\t%s\nquiz.%s.why\t%s\n", $1, $5, $1, $7
            if ($4 != "-") { n = split($4, c, ";"); for (i = 1; i <= n; i++) { l = c[i]; sub(/^[^=]*=/, "", l); printf "quiz.%s.c%d\t%s\n", $1, i, l } }
        }'
} | awk -F'\t' '!seen[$1]++' | LC_ALL=C sort
