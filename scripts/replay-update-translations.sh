#!/usr/bin/env bash
# Regenerer la traduction francaise a partir des sources QML et C++.
#
# Outils requis : lupdate et lrelease (paquet qttools).
# Sous Windows ils sont fournis par PySide6 :
#   C:/Users/<user>/AppData/Local/Programs/Python/Python312/Lib/site-packages/PySide6/lupdate.exe
# On peut les passer par variable d'environnement :
#   LUPDATE=/chemin/lupdate LRELEASE=/chemin/lrelease bash scripts/replay-update-translations.sh
set -e

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PYSIDE="${PYSIDE:-}"
LUPDATE="${LUPDATE:-$PYSIDE/lupdate.exe}"
LRELEASE="${LRELEASE:-$PYSIDE/lrelease.exe}"

if ! command -v "$LUPDATE" >/dev/null 2>&1 && [ ! -x "$LUPDATE" ]; then
	echo "lupdate introuvable. Installe PySide6 (pip install PySide6-Essentials) ou passe LUPDATE=..." >&2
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
