#!/bin/sh
# Baut TapTouch, legt es nach /Applications und startet es von dort.
# Die Kopie im Bau-Ordner wird entfernt: Zwei Apps mit derselben Kennung auf
# der Platte bringen den Start bei der Anmeldung durcheinander.
set -eu
cd "$(dirname "$0")/.."

TARGET="/Applications/TapTouch.app"
scripts/build-app.sh
pkill -TERM -f "TapTouch.app/Contents/MacOS/TapTouch" 2>/dev/null || true
sleep 1.5
rm -rf "$TARGET"
ditto build/TapTouch.app "$TARGET"
rm -rf build/TapTouch.app
codesign --verify --strict "$TARGET"
open "$TARGET"
echo "Installiert und gestartet: $TARGET"
