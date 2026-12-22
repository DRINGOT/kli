#!/usr/bin/env bats
# Interface language: selection, catalog loading, fallback, catalog
# completeness. No cluster needed.

load ../lib/helpers

setup() {
    setup_kli_env
    unset KLI_LANG LANG
    load_kli_lib
    I18N="$KLI_ROOT/share/i18n"
}

@test "lang: KLI_LANG, then the locale; unknown and C are English" {
    [ "$(KLI_LANG=fr kli_lang)" = fr ]
    [ "$(LANG=es_ES.UTF-8 kli_lang)" = es ]
    [ "$(LC_ALL=ja_JP.UTF-8 LANG=fr_FR.UTF-8 kli_lang)" = ja ]
    [ "$(LANG=de_DE.UTF-8 kli_lang)" = en ]
    [ "$(LANG=C kli_lang)" = en ]
    [ "$(kli_lang)" = en ]
}

@test "lang=auto in the config follows the environment" {
    KLI_CFG_lang=auto
    [ "$(KLI_LANG=fr kli_lang)" = fr ]
    [ "$(LANG=ja_JP.UTF-8 kli_lang)" = ja ]
    [ "$(kli_lang)" = en ]
}

@test "lang: simplified Chinese only; traditional falls back to English" {
    [ "$(LANG=zh_CN.UTF-8 kli_lang)" = zh ]
    [ "$(LANG=zh_TW.UTF-8 kli_lang)" = en ]
    [ "$(LANG=zh_HK.UTF-8 kli_lang)" = en ]
    [ "$(KLI_LANG=zh-Hant kli_lang)" = en ]
}

@test "lang: lang= in the config wins over the environment" {
    printf 'lang=fr\n' > "$KLI_CONFIG_DIR/config"
    kli_load_config
    [ "$(KLI_LANG=es kli_lang)" = fr ]
}

@test "catalog: a loaded text replaces the English one, \\n becomes a line break" {
    mkdir -p "$BATS_TEST_TMPDIR/data/i18n/fr"
    printf '# comment\nt.one=un\nt.two=deux\\ntrois\nbad id=x\n' > "$BATS_TEST_TMPDIR/data/i18n/fr/messages"
    KLI_DATA_DIR="$BATS_TEST_TMPDIR/data" KLI_LANG=fr kli_i18n_load
    [ "$KLI_LANG_ACTIVE" = fr ]
    [ "$(kli_t t.one one)" = un ]
    [ "$(kli_t t.two two)" = $'deux\ntrois' ]
    kli_tv v t.one one
    [ "$v" = un ]
}

@test "catalog: a missing id or a missing catalog falls back to the English text" {
    KLI_DATA_DIR="$BATS_TEST_TMPDIR/none" KLI_LANG=fr kli_i18n_load
    [ "$KLI_LANG_ACTIVE" = en ]
    [ "$(kli_t no.such.id 'English text')" = "English text" ]
    KLI_LANG=fr kli_i18n_load
    [ "$KLI_LANG_ACTIVE" = fr ]
    [ "$(kli_t no.such.id 'English text')" = "English text" ]
}

@test "catalog: forcing English (plain output) ignores a loaded catalog" {
    KLI_LANG=fr kli_i18n_load
    [ "$(kli_t doctor.diagnosis Diagnosis)" = Diagnostic ]
    KLI_LANG_ACTIVE=en
    [ "$(kli_t doctor.diagnosis Diagnosis)" = Diagnosis ]
}

@test "catalog: the catalog is parsed, never executed" {
    mkdir -p "$BATS_TEST_TMPDIR/data/i18n/fr"
    printf 't.x=$(touch %s/pwned)`id`\n' "$BATS_TEST_TMPDIR" > "$BATS_TEST_TMPDIR/data/i18n/fr/messages"
    KLI_DATA_DIR="$BATS_TEST_TMPDIR/data" KLI_LANG=fr kli_i18n_load
    [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
    [[ "$(kli_t t.x x)" == *'$(touch'* ]] || false
}

@test "data files: a translated card is used, else the English one" {
    KLI_LANG=fr kli_i18n_load
    [ "$(kli_data_file concepts pod.txt)" = "$KLI_DATA_DIR/i18n/fr/concepts/pod.txt" ]
    [ "$(kli_data_file concepts no-such.txt)" = "$KLI_DATA_DIR/concepts/no-such.txt" ]
}

@test "ids: every catalog has exactly the ids of the code, without | in texts" {
    local ids lang f
    ids=$("$KLI_ROOT/tests/i18n-ids.sh" | cut -f1)
    [ -n "$ids" ]
    for f in "$I18N"/*/messages; do
        lang=$(basename "$(dirname "$f")")
        run diff <(printf '%s\n' "$ids") <(grep -v '^#' "$f" | grep -v '^$' | cut -d= -f1)
        [ "$status" -eq 0 ] || { echo "$lang: $output"; false; }
        run grep -n '|' "$f"
        [ "$status" -ne 0 ] || { echo "$lang has |: $output"; false; }
    done
}

@test "ids: every id used in the code has an English text" {
    run bash -c "'$KLI_ROOT/tests/i18n-ids.sh' | awk -F'\t' '\$2 == \"\"'"
    [ -z "$output" ]
}

@test "doctor overlays: same rules, same number of causes, same placeholders" {
    local d f id o lang
    for d in "$I18N"/*/doctor; do
        [ -d "$d" ] || continue
        lang=$(basename "$(dirname "$d")")
        for f in "$KLI_ROOT"/share/doctor/rules/*.rule "$KLI_ROOT"/share/doctor/rules/gke/*.rule; do
            id=$(sed -n 's/^id=//p' "$f")
            o="$d/$id.rule"
            [ -f "$o" ] || { echo "$lang: no overlay for $id"; false; }
            [ "$(grep -c '^cause=' "$f")" = "$(grep -c '^cause=' "$o")" ] || { echo "$lang/$id: causes"; false; }
            [ "$(grep -E '^(title|summary|cause)=' "$f" | grep -o '{[a-z_]*}' | sort | tr '\n' ' ')" = \
              "$(grep -o '{[a-z_]*}' "$o" | sort | tr '\n' ' ')" ] || { echo "$lang/$id: placeholders"; false; }
        done
    done
}

@test "concept cards: every card translated, same docs link" {
    local d f lang
    for d in "$I18N"/*/concepts; do
        [ -d "$d" ] || continue
        lang=$(basename "$(dirname "$d")")
        for f in "$KLI_ROOT"/share/concepts/*.txt; do
            [ -f "$d/$(basename "$f")" ] || { echo "$lang: no $(basename "$f")"; false; }
            [ "$(tail -1 "$f")" = "$(tail -1 "$d/$(basename "$f")")" ] || { echo "$lang/$(basename "$f"): docs line"; false; }
        done
    done
}

@test "doctor: the diagnosis follows the language, --plain stays English" {
    command -v jq >/dev/null || skip "jq is required for --from-dir"
    local data="$KLI_ROOT/tests/unit/data/doctor/oom"
    run env KLI_LANG=fr KLI_DOCTOR_GKE=0 "$KLI_ROOT/libexec/kli-doctor" --plain --from-dir "$data"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Likely causes (ranked)"* ]] || false
    [[ "$output" != *"Causes probables"* ]] || false
    # The screen preview path uses the translated rule.
    load_kli_lib
    KLI_LANG=fr kli_i18n_load
    R_id=oomkilled; R_title=x; R_summary=x; R_causes=(a)
    KLI_DATA_DIR="$KLI_ROOT/share"
    source /dev/stdin <<<"$(sed -n '/^doc_rule_l10n() {/,/^}/p' "$KLI_ROOT/libexec/kli-doctor")"
    doc_rule_l10n
    [[ "$R_title" == OOMKilled*"conteneur"* ]] || false
    [ "${#R_causes[@]}" -eq 3 ]
}

@test "home menu: translated names keep the columns aligned (CJK counts 2)" {
    run bash -c "printf 'Santé|x\nNœuds|x\n検索|x\nabc|x\n' | LC_ALL=C awk -F'|' '
        function cols(s,    t, w) { t = s; w = gsub(/[\343-\351\357]/, \"\", t); t = s; return length(s) - gsub(/[\200-\277]/, \"\", t) + w }
        { print cols(\$1) }'"
    [ "$output" = $'5\n5\n4\n3' ]
    grep -q "LC_ALL=C awk -F'|'" "$KLI_ROOT/libexec/kli"
}

@test "confirm: y always works, the language adds its own letter" {
    load_kli_lib
    KLI_LANG=fr kli_i18n_load
    export KLI_TEST_CONTEXT=dev-cluster
    run kli_confirm deploy/web <<<"o"
    [ "$status" -eq 0 ]
    run kli_confirm deploy/web <<<"O"
    [ "$status" -eq 0 ]
    run kli_confirm deploy/web <<<"Y"
    [ "$status" -eq 0 ]
    run kli_confirm deploy/web <<<"n"
    [ "$status" -ne 0 ]
    run kli_confirm deploy/web <<<""
    [ "$status" -ne 0 ]
    [[ "$output" == *"Annulé"* ]] || false
}

@test "config: writing a key keeps comments and other keys, empty removes it" {
    printf '# mine\nclock=off\nlang=es\n  lang = ja\n' > "$KLI_CONFIG_DIR/config"
    kli_config_set lang fr
    [ "$(cat "$KLI_CONFIG_DIR/config")" = $'# mine\nclock=off\nlang=fr' ]
    [ "$KLI_CFG_lang" = fr ]
    kli_config_set lang ''
    [ "$(cat "$KLI_CONFIG_DIR/config")" = $'# mine\nclock=off' ]
    run kli_config_set no_such_key x
    [ "$status" -eq 2 ]
    run kli_config_set lang $'fr\nprod_patterns=*'
    [ "$status" -eq 2 ]
    ! grep -q prod_patterns "$KLI_CONFIG_DIR/config" || false
}

@test "kli lang: sets, lists in English when piped, refuses unknown codes" {
    run "$KLI_ROOT/libexec/kli-lang" fr
    [ "$status" -eq 0 ]
    grep -qx 'lang=fr' "$KLI_CONFIG_DIR/config"
    run "$KLI_ROOT/libexec/kli-lang"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'CODE\tNAME\tNOTE\tCURRENT' ]] || false
    [[ "$output" == *$'fr\tFrançais\t\t*'* ]] || false
    [[ "$output" == *"Follow the system"* ]] || false
    run "$KLI_ROOT/libexec/kli-lang" xx
    [ "$status" -eq 2 ]
    grep -qx 'lang=fr' "$KLI_CONFIG_DIR/config"
    run "$KLI_ROOT/libexec/kli-lang" auto
    [ "$status" -eq 0 ]
    ! grep -q '^lang=' "$KLI_CONFIG_DIR/config" || false
}
