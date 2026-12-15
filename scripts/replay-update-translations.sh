#!/usr/bin/env bash
# Regenerer la traduction francaise a partir des sources QML et C++.
#
# Outils requis : lupdate et lrelease.
#  - Linux : paquet qt6-tools (lupdate6/lrelease6 ou lupdate/lrelease),
#    ou PySide6 pip (pyside6-lupdate / pyside6-lrelease).
#  - Windows : PySide6 fournit lupdate.exe/lrelease.exe :
#    C:/Users/<user>/AppData/Local/Programs/Python/Python312/Lib/site-packages/PySide6/lupdate.exe
# On peut toujours forcer les chemins par variable d'environnement :
#   LUPDATE=/chemin/lupdate LRELEASE=/chemin/lrelease bash scripts/replay-update-translations.sh
set -e

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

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

echo "=== Extraction des chaines ==="
"$LUPDATE" gui/src/qml/*.qml gui/src/*.cpp -ts "$TS"

echo "=== Compilation du catalogue ==="
"$LRELEASE" "$TS" -qm "$QM"

echo "=== OK ==="
echo "Traduis les nouvelles entrees dans $TS puis relance ce script."
