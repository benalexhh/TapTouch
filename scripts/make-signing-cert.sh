#!/bin/sh
# Legt einmalig ein selbstsigniertes Code-Signing-Zertifikat "TapTouch Local"
# in einem eigenen Schluesselbund an. Damit bleibt die Freigabe
# "Bedienungshilfen" ueber Neubauten der App hinweg erhalten.
#
# Eigener Schluesselbund statt Login-Schluesselbund: Der laesst sich ohne
# Rueckfrage entsperren, auch ueber SSH. Er enthaelt nur dieses eine,
# ausserhalb dieses Macs wertlose Zertifikat; das Passwort unten ist deshalb
# kein Geheimnis.
set -eu

NAME="TapTouch Local"
KEYCHAIN="$HOME/Library/Keychains/TapTouchSigning.keychain-db"
PASSWORD="taptouch"

if [ -f "$KEYCHAIN" ]; then
    echo "Schluesselbund gibt es schon: $KEYCHAIN"
    exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cert.conf" <<CONF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CONF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cert.conf" 2>/dev/null
openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -name "$NAME" -out "$TMP/id.p12" -passout "pass:$PASSWORD" 2>/dev/null

security create-keychain -p "$PASSWORD" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"          # nie automatisch sperren
security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
security import "$TMP/id.p12" -k "$KEYCHAIN" -P "$PASSWORD" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASSWORD" "$KEYCHAIN" >/dev/null
echo "Zertifikat \"$NAME\" angelegt in $KEYCHAIN"
