#!/usr/bin/env bash
# install.sh - KLI Installation Script
# Usage: ./install.sh [--prefix DIR]   (default prefix: /usr/local)

set -e
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# kli-ui finds kli-lib through SCRIPT_DIR.
SCRIPT_DIR="$REPO_DIR/libexec"
source "$SCRIPT_DIR/kli-ui" || exit 1
VERSION=$(cat "$REPO_DIR/VERSION" 2>/dev/null || echo "1.0.1")

PREFIX="/usr/local"
[[ "${1:-}" == "--prefix" && -n "${2:-}" ]] && PREFIX="$2"
BIN_DIR="$PREFIX/bin"
# Same tree as the repository: <dir>/libexec (scripts), <dir>/share (doctor
# rules, labs, pricing tables), <dir>/VERSION. Only `kli` is exposed on PATH.
INSTALL_DIR="$PREFIX/libexec/kli"

draw_logo "$VERSION"
draw_status_bar "installation"

check_dependency() {
    if command -v "$1" &> /dev/null; then
        printf "  ${G}${ICON_OK}${NC}  %-10s ${D}%s${NC}\n" "$1" "$(command -v "$1")"
    elif [[ "$2" == "required" ]]; then
        printf "  ${R}${ICON_ERR}${NC}  %-10s ${R}MISSING${NC}\n" "$1"
        MISSING=1
    else
        printf "  ${Y}${ICON_WARN}${NC}  %-10s ${Y}optional${NC} ${D}%s${NC}\n" "$1" "$3"
    fi
}

echo -e "${B}Checking system...${NC}"
MISSING=0
check_dependency kubectl required
check_dependency fzf     required
check_dependency curl    required
check_dependency jq      optional "richer health, waste and doctor output"
check_dependency openssl optional "certificate expiry"
check_dependency gcloud  optional "GKE module"
check_dependency kind    optional "kli lab"
[[ "$MISSING" -eq 1 ]] && exit 1
kli_check_fzf || exit 1

echo -e "\n${B}Installing...${NC}"
SUDO=""
mkdir -p "$BIN_DIR" "$INSTALL_DIR" 2>/dev/null || true
[[ ! -w "$BIN_DIR" || ! -w "$INSTALL_DIR" ]] && SUDO="sudo"
[[ -n "$SUDO" ]] && echo -e "  ${Y}${ICON_WARN}${NC}  ${D}Requesting sudo privileges...${NC}"
$SUDO mkdir -p "$BIN_DIR" "$INSTALL_DIR"

# v0.2 copied every module into bin/: remove those so stale modules cannot
# shadow the new layout.
LEGACY=(kli-engine kli-ui kli-ctx kli-ns kli-top kli-node kli-find kli-logs kli-exec kli-restart kli-events kli-cp kli-apply VERSION)
for f in "${LEGACY[@]}"; do
    if [[ -f "$BIN_DIR/$f" && ! -L "$BIN_DIR/$f" ]] && grep -qs 'kli' "$BIN_DIR/$f" 2>/dev/null; then
        [[ "$f" == "VERSION" ]] && ! grep -qsE '^0\.[0-2]\.' "$BIN_DIR/$f" && continue
        $SUDO rm -f "$BIN_DIR/$f"
    fi
done

# v0.3 development builds kept scripts and data flat in $INSTALL_DIR.
for f in "$INSTALL_DIR"/kli "$INSTALL_DIR"/kli-*; do
    [[ -f "$f" ]] && $SUDO rm -f "$f"
done
for d in doctor labs packs docs data quiz; do
    [[ -d "$INSTALL_DIR/$d" ]] && $SUDO rm -rf "${INSTALL_DIR:?}/$d"
done

# Sourced libraries are not executable.
NON_EXEC=" kli-ui kli-lib "

$SUDO rm -rf "${INSTALL_DIR:?}/libexec" "${INSTALL_DIR:?}/share" "${INSTALL_DIR:?}/completions"
$SUDO mkdir -p "$INSTALL_DIR/libexec" "$INSTALL_DIR/completions"
COUNT=0
for path in "$REPO_DIR"/libexec/kli "$REPO_DIR"/libexec/kli-*; do
    [[ -f "$path" ]] || continue
    f=$(basename "$path")
    $SUDO cp -f "$path" "$INSTALL_DIR/libexec/$f"
    if [[ "$NON_EXEC" == *" $f "* ]]; then
        $SUDO chmod 644 "$INSTALL_DIR/libexec/$f"
    else
        $SUDO chmod 755 "$INSTALL_DIR/libexec/$f"
    fi
    COUNT=$((COUNT + 1))
done
printf "  ${G}${ICON_OK}${NC}  %-12s ${D}› %s (%d files)${NC}\n" "scripts" "$INSTALL_DIR/libexec" "$COUNT"

$SUDO cp -R "$REPO_DIR/share" "$INSTALL_DIR/share"
printf "  ${G}${ICON_OK}${NC}  %-12s ${D}› %s${NC}\n" "data" "$INSTALL_DIR/share"
$SUDO cp -f "$REPO_DIR/VERSION" "$INSTALL_DIR/VERSION"
$SUDO cp -f "$REPO_DIR/completions/kli-completion" "$INSTALL_DIR/completions/kli-completion"
$SUDO chmod 644 "$INSTALL_DIR/VERSION" "$INSTALL_DIR/completions/kli-completion"

$SUDO ln -sf "$INSTALL_DIR/libexec/kli" "$BIN_DIR/kli"
$SUDO ln -sf "$INSTALL_DIR/completions/kli-completion" "$BIN_DIR/kli-completion"
printf "  ${G}${ICON_OK}${NC}  %-12s ${D}› %s/kli${NC}\n" "link" "$BIN_DIR"

echo -e "${D}──────────────────────────────────────────${NC}"
echo -e "${G}✔  Installation complete!${NC}\n"
echo -e "   ${B}Quick Start:${NC}"
echo -e "   ${G}›${NC} kli            ${D}# Launch interactive mode${NC}"
echo -e "   ${G}›${NC} kli health     ${D}# Everything broken, on one screen${NC}"
echo -e "   ${G}›${NC} kli doctor     ${D}# Diagnose a failing workload${NC}"
echo -e "   ${G}›${NC} kli --readonly ${D}# Look, don't touch${NC}"
echo -e "   ${G}›${NC} kli --help     ${D}# View all commands${NC}"
echo -e "\n   ${D}Shell completion:${NC}"
echo -e "   ${G}›${NC} echo 'source $BIN_DIR/kli-completion' >> ~/.zshrc\n"
