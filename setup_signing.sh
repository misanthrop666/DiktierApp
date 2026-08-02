#!/bin/bash
# Einmalig ausführen! Erstellt ein stabiles Code-Signing-Zertifikat in der Login-Keychain.
# Danach bleibt die CDHash konstant → Berechtigungen müssen nach Rebuilds NICHT neu erteilt werden.

set -e

CERT_NAME="DiktierApp Sign"
KEYCHAIN=~/Library/Keychains/login.keychain-db

echo "🔐 Prüfe ob Zertifikat '$CERT_NAME' bereits existiert..."
if security find-certificate -c "$CERT_NAME" "$KEYCHAIN" &>/dev/null 2>&1; then
    echo "✅ Zertifikat existiert bereits — kein Setup nötig."
    echo "   build.sh verwendet es automatisch."
    exit 0
fi

echo "📝 Erstelle selbst-signiertes Code-Signing-Zertifikat..."
TMPDIR=$(mktemp -d)
KEY="$TMPDIR/key.pem"
CERT="$TMPDIR/cert.pem"
P12="$TMPDIR/cert.p12"
EXT="$TMPDIR/ext.cnf"

cat > "$EXT" << 'EOF'
[req]
distinguished_name = req_dn
x509_extensions    = v3_cs

[req_dn]

[v3_cs]
basicConstraints   = critical, CA:false
keyUsage           = critical, digitalSignature
extendedKeyUsage   = critical, codeSigning
subjectKeyIdentifier = hash
EOF

openssl genrsa -out "$KEY" 2048 2>/dev/null
openssl req -new -x509 -key "$KEY" -out "$CERT" -days 3650 \
    -subj "/CN=$CERT_NAME" \
    -config "$EXT" -extensions v3_cs 2>/dev/null

# P12 ohne Passwort
openssl pkcs12 -export -out "$P12" -inkey "$KEY" -in "$CERT" \
    -passout pass: -legacy 2>/dev/null || \
openssl pkcs12 -export -out "$P12" -inkey "$KEY" -in "$CERT" \
    -passout pass: 2>/dev/null

echo ""
echo "📦 Importiere Zertifikat in Login-Keychain..."
echo "   (macOS fragt ggf. nach dem Keychain-Passwort)"
security import "$P12" \
    -k "$KEYCHAIN" \
    -P "" \
    -T /usr/bin/codesign \
    -A 2>/dev/null || true

echo ""
echo "🔑 Setze Vertrauen für Code-Signing..."
echo "   (macOS fragt nach dem Login-Passwort — das ist einmalig nötig)"
security add-trusted-cert \
    -p codeSign \
    -k "$KEYCHAIN" \
    "$CERT"

rm -rf "$TMPDIR"

echo ""
echo "✅ Fertig! Zertifikat '$CERT_NAME' ist bereit."
echo "   Ab sofort: nach jedem build.sh KEINE Berechtigungen mehr neu erteilen."
