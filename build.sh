#!/bin/bash
set -e

cd "$(dirname "$0")"

echo "🎨 Generiere Icon..."
swift make_icon.swift

echo "🔨 Kompiliere..."
swift build -c release

echo "📦 Erstelle App-Bundle..."
rm -rf DiktierApp.app
mkdir -p DiktierApp.app/Contents/MacOS
mkdir -p DiktierApp.app/Contents/Resources

cp .build/release/DiktierApp DiktierApp.app/Contents/MacOS/DiktierApp
cp Info.plist DiktierApp.app/Contents/Info.plist
[ -f DiktierApp.icns ] && cp DiktierApp.icns DiktierApp.app/Contents/Resources/DiktierApp.icns

# Wähle stabile Signing-Identity: Apple Development > DiktierApp Sign > ad-hoc
APPLE_DEV=$(security find-identity -p codesigning -v 2>/dev/null | grep "Apple Development" | head -1 | awk -F'"' '{print $2}')
CUSTOM_CERT="DiktierApp Sign"
KEYCHAIN=~/Library/Keychains/login.keychain-db

if [ -n "$APPLE_DEV" ]; then
    echo "✍️  Signiere (Apple Development: $APPLE_DEV)..."
    SIGN_ID="$APPLE_DEV"
    STABLE_SIGN=true
elif security find-identity -p codesigning -v "$KEYCHAIN" 2>/dev/null | grep -q "$CUSTOM_CERT"; then
    echo "✍️  Signiere (stabiles Zertifikat: '$CUSTOM_CERT')..."
    SIGN_ID="$CUSTOM_CERT"
    STABLE_SIGN=true
else
    echo "✍️  Signiere (ad-hoc — Berechtigungen werden nach Rebuild zurückgesetzt)..."
    SIGN_ID="-"
    STABLE_SIGN=false
fi

codesign --force --deep --sign "$SIGN_ID" --entitlements DiktierApp.entitlements DiktierApp.app
xattr -cr DiktierApp.app

echo ""
echo "📲 Installiere in /Applications/..."
pkill DiktierApp 2>/dev/null || true
sleep 0.5
cp -r DiktierApp.app /Applications/
xattr -cr /Applications/DiktierApp.app
mdimport /Applications/DiktierApp.app 2>/dev/null

if [ "$STABLE_SIGN" = false ]; then
    echo "🔐 TCC-Einträge zurücksetzen (ad-hoc-Build)..."
    tccutil reset Accessibility de.laboxx.diktierapp 2>/dev/null || true
    tccutil reset Microphone    de.laboxx.diktierapp 2>/dev/null || true
fi

echo "✅ DiktierApp.app fertig"
echo ""
if [ "$STABLE_SIGN" = true ]; then
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Stabiles Zertifikat aktiv → Berechtigungen bleiben erhalten."
    echo "App starten: open /Applications/DiktierApp.app"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
else
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "NACH DIESEM BUILD — Berechtigungen neu erteilen:"
    echo ""
    echo "1) open /Applications/DiktierApp.app"
    echo "2) Oranger Banner → Eingabehilfen einschalten"
    echo "3) Beim ersten ⌥Space → Mikrofon erlauben"
    echo ""
    echo "Dauerhaft lösen: bash setup_signing.sh (einmalig)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
fi
