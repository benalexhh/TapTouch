#!/bin/sh
# Baut die Datei fuer ein Release: build/release/TapTouch-<Version>.zip
# Die App darin ist ad hoc signiert, damit sie nicht an einem Zertifikat
# haengt, das es nur auf dem bauenden Mac gibt.
set -eu
cd "$(dirname "$0")/.."

VERSION="$(cat VERSION)"
OUT="build/release"
rm -rf "$OUT"
mkdir -p "$OUT"
ADHOC=1 APP="$OUT/TapTouch.app" scripts/build-app.sh
codesign --verify --strict "$OUT/TapTouch.app"
ditto -c -k --keepParent "$OUT/TapTouch.app" "$OUT/TapTouch-$VERSION.zip"
# Die ausgepackte App wieder entfernen: Eine zweite App mit derselben Kennung auf der Platte
# kann macOS beim Start bei der Anmeldung statt der eigentlichen starten, und ihr fehlen
# dann die Freigaben.
rm -rf "$OUT/TapTouch.app"
shasum -a 256 "$OUT/TapTouch-$VERSION.zip"
echo "Fertig: $OUT/TapTouch-$VERSION.zip"
