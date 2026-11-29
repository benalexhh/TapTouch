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
shasum -a 256 "$OUT/TapTouch-$VERSION.zip"
echo "Fertig: $OUT/TapTouch-$VERSION.zip"
