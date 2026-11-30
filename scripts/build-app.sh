#!/bin/sh
# Baut build/TapTouch.app und signiert es.
set -eu
cd "$(dirname "$0")/.."

IDENTITY="TapTouch Local"
APP="${APP:-build/TapTouch.app}"
VERSION="$(cat VERSION)"
# Alle Sprachen, die macOS mitbringt: So liefert das System Programmnamen und Dialoge in der
# Sprache des Nutzers. TapTouchs eigene Texte sind deutsch oder englisch (Texts.swift).
LOCALIZATIONS=""
for code in en de ar ca cs da el en_AU en_CA en_GB en_IN en_PH es es_419 es_US fi fr fr_CA he hi hr hu id it \
    ja ko ms nl no pl pt_BR pt_PT ro ru sk sl sv th tr uk vi zh_CN zh_HK zh_TW; do
    LOCALIZATIONS="$LOCALIZATIONS<string>$code</string>"
done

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
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array>$LOCALIZATIONS</array>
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
