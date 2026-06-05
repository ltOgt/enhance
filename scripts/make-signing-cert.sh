#!/bin/bash
# Creates a self-signed code-signing identity ("enhance-dev") so the app's
# signature — and therefore its Screen Recording TCC grant — stays stable
# across rebuilds. Ad-hoc signatures change on every build, which makes
# macOS re-prompt for permission each time.
#
# Run once: bash scripts/make-signing-cert.sh
# (asks for your password for the system trust step)
set -euo pipefail

NAME="enhance-dev"

if security find-identity -v -p codesigning | grep -q "$NAME"; then
    echo "Signing identity '$NAME' already exists — nothing to do."
    exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "▸ Generating self-signed code-signing certificate '$NAME'…"
openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" \
    -subj "/CN=$NAME" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" \
    -addext "basicConstraints=critical,CA:FALSE"

# Import key + cert as PEMs directly — modern openssl's PKCS#12 output uses
# algorithms the old SecKeychainItemImport parser rejects (MAC verification
# failed), so we avoid the p12 container entirely.
echo "▸ Importing into login keychain…"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
security import "$TMP/cert.pem" -k "$KEYCHAIN"
security import "$TMP/key.pem" -k "$KEYCHAIN" -T /usr/bin/codesign

echo "▸ Trusting it for code signing (sudo — enter your password)…"
sudo security add-trusted-cert -d -r trustRoot -p codeSign \
    -k /Library/Keychains/System.keychain "$TMP/cert.pem"

echo "▸ Verifying…"
security find-identity -v -p codesigning | grep "$NAME"

echo "✓ Done. 'make app' will now sign with '$NAME'."
echo "  Note: the FIRST codesign may pop a keychain dialog — click 'Always Allow'."
