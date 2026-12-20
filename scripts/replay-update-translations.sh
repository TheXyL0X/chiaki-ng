#!/usr/bin/env bash
# Regenere la traduction francaise a partir des sources QML et C++.
#
# Usage :
#   bash scripts/replay-update-translations.sh          # lupdate + verification + lrelease
#   bash scripts/replay-update-translations.sh --check  # verifie TS et QM sans modifier TS
#
# Outils requis : lupdate et lrelease.
#  - Linux : paquet qt6-tools (lupdate6/lrelease6 ou lupdate/lrelease),
#    ou PySide6 pip (pyside6-lupdate / pyside6-lrelease).
#  - Windows : PySide6 fournit lupdate.exe/lrelease.exe :
#    C:/Users/<user>/AppData/Local/Programs/Python/Python312/Lib/site-packages/PySide6/lupdate.exe
# On peut toujours forcer les chemins par variable d'environnement :
#   LUPDATE=/chemin/lupdate LRELEASE=/chemin/lrelease bash scripts/replay-update-translations.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODE="update"
case "${1:-}" in
	""|update) ;;
	--check) MODE="check" ;;
	-h|--help)
		sed -n '2,15p' "${BASH_SOURCE[0]}"
		exit 0
		;;
	*)
		echo "Option inconnue : $1 (utilise --check ou rien)" >&2
		exit 2
		;;
esac

pick_tool() {
	# $1 = var name, $2.. = candidate commands/paths
	local var="$1"; shift
	if [ -n "${!var:-}" ]; then
		command -v "${!var}" >/dev/null 2>&1 && { echo "${!var}"; return; }
		[ -x "${!var}" ] && { echo "${!var}"; return; }
	fi
	for c in "$@"; do
		command -v "$c" >/dev/null 2>&1 && { echo "$c"; return; }
	done
	echo ""
}

LUPDATE="$(pick_tool LUPDATE lupdate lupdate6 pyside6-lupdate "${PYSIDE:-}/lupdate.exe")"
LRELEASE="$(pick_tool LRELEASE lrelease lrelease6 pyside6-lrelease "${PYSIDE:-}/lrelease.exe")"

if [ -z "$LUPDATE" ] || [ -z "$LRELEASE" ]; then
	echo "lupdate/lrelease introuvables. Installe qt6-tools (Linux), PySide6-Essentials (pip, fournit pyside6-lupdate/pyside6-lrelease) ou passe LUPDATE=... LRELEASE=..." >&2
	exit 1
fi

TS="gui/src/translations/replay_fr.ts"
QM="gui/src/translations/replay_fr.qm"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/replay-i18n.XXXXXX")"
TMP_QM="$TMP_DIR/replay_fr.qm"
trap 'rm -rf "$TMP_DIR"' EXIT

if [ "$MODE" = "update" ]; then
	echo "=== Extraction des chaines ==="
	"$LUPDATE" gui/src/qml/*.qml gui/src/*.cpp -ts "$TS"
else
	echo "=== Verification du catalogue (sans modifier $TS) ==="
fi

# lupdate marque chaque nouvelle entree avec type="unfinished". On refuse de
# compiler tant qu'il en reste : le fichier .qm publie ne doit jamais etre
# partiellement traduit.
if grep -q 'type="unfinished"' "$TS"; then
	UNFINISHED_COUNT="$(grep -c 'type="unfinished"' "$TS" || true)"
	echo "Erreur : $UNFINISHED_COUNT traduction(s) non terminee(s) dans $TS." >&2
	echo "Entrees a completer (contexte / source) :" >&2
	awk '
		/<context>/ { ctx = "" }
		/<name>/ { line = $0; sub(/.*<name>/, "", line); sub(/<\/name>.*/, "", line); ctx = line }
		/<source>/ { src = $0; sub(/.*<source>/, "", src); sub(/<\/source>.*/, "", src) }
		/type="unfinished"/ { printf "  [%s] %s\n", ctx, src }
	' "$TS" >&2
	echo "Complete ces entrees dans $TS (supprime type=\"unfinished\"), puis relance ce script." >&2
	exit 1
fi

echo "=== Compilation du catalogue ==="
LRELEASE_OUT="$("$LRELEASE" "$TS" -qm "$TMP_QM" 2>&1)"
printf '%s\n' "$LRELEASE_OUT"

# Garde-fou supplementaire : lrelease signale aussi les traductions vides.
if ! printf '%s\n' "$LRELEASE_OUT" | grep -Eq '\([0-9]+ finished and 0 unfinished\)'; then
	echo "Erreur : lrelease signale des traductions non terminees ou vides dans $TS." >&2
	grep -n -B4 'type="unfinished"' "$TS" >&2 || true
	exit 1
fi

if [ "$MODE" = "check" ]; then
	if [ ! -f "$QM" ]; then
		echo "Erreur : $QM est absent. Lance le script sans --check." >&2
		exit 1
	fi
	if ! cmp -s "$TMP_QM" "$QM"; then
		echo "Erreur : $QM n'est pas a jour par rapport a $TS. Lance le script sans --check." >&2
		exit 1
	fi
	echo "=== OK : TS complet et QM a jour ==="
	exit 0
fi

mv -f "$TMP_QM" "$QM"
echo "=== OK ==="
echo "Catalogue compile : $QM"
