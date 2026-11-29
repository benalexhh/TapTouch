#!/bin/sh
# Baut build/TapTouch.app und signiert es.
set -eu
cd "$(dirname "$0")/.."

IDENTITY="TapTouch Local"
APP="${APP:-build/TapTouch.app}"
VERSION="$(cat VERSION)"

swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/TapTouch "$APP/Contents/MacOS/TapTouch"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.TapTouch</string>
    <key>CFBundleName</key><string>TapTouch</string>
    <key>CFBundleExecutable</key><string>TapTouch</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>27.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

KEYCHAIN="$HOME/Library/Keychains/TapTouchSigning.keychain-db"
# ADHOC=1 erzwingt die Ad-hoc-Signatur (fuer ein Release, das auf fremden Macs laufen soll).
if [ "${ADHOC:-0}" != "1" ] && [ -f "$KEYCHAIN" ]; then
    security unlock-keychain -p taptouch "$KEYCHAIN"
    codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" --identifier local.TapTouch "$APP"
    echo "Signiert mit \"$IDENTITY\"."
else
    codesign --force --sign - --identifier local.TapTouch "$APP"
    echo "WARNUNG: ad hoc signiert. Die Freigabe \"Bedienungshilfen\" muss nach jedem Neubau neu erteilt werden."
    echo "         Dauerhaft: einmal scripts/make-signing-cert.sh ausfuehren."
fi
echo "Fertig: $APP"
