#!/bin/bash
# Fabrique dist/Dotch-<version>.dmg (+ dist/Dotch.dmg).
#
# Signature Developer ID + notarisation Apple si ces variables sont définies :
#   DEVELOPER_ID          "Developer ID Application: Ton Nom (TEAMID)"
#   APPLE_ID              ton identifiant Apple
#   APPLE_TEAM_ID         l'identifiant d'équipe (10 caractères)
#   APPLE_APP_PASSWORD    un mot de passe spécifique à l'app (appleid.apple.com)
# Sans elles : signature locale (ad hoc), et macOS avertira à la première ouverture.
set -euo pipefail
cd "$(dirname "$0")/.."

./build.sh
VERSION=$(cat VERSION)
APP=build/Dotch.app
DIST=dist
rm -rf "$DIST" && mkdir -p "$DIST"

if [ -n "${DEVELOPER_ID:-}" ]; then
    echo "→ Signature Developer ID (runtime renforcé)"
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
    codesign --verify --strict --verbose=2 "$APP"
else
    echo "⚠︎ DEVELOPER_ID absent : signature ad hoc. macOS affichera un avertissement à l'ouverture."
fi

echo "→ Création du .dmg"
STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
DMG="$DIST/Dotch-$VERSION.dmg"
hdiutil create -volname "Dotch" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

if [ -n "${DEVELOPER_ID:-}" ]; then
    codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG"
    if [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
        echo "→ Notarisation (quelques minutes)"
        xcrun notarytool submit "$DMG" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" \
            --password "$APPLE_APP_PASSWORD" --wait
        xcrun stapler staple "$DMG"
    else
        echo "⚠︎ APPLE_ID / APPLE_TEAM_ID / APPLE_APP_PASSWORD absents : pas de notarisation."
    fi
fi

cp "$DMG" "$DIST/Dotch.dmg"
SHA=$(shasum -a 256 "$DMG" | awk '{print $1}')
echo "$SHA" > "$DIST/Dotch-$VERSION.dmg.sha256"
echo "OK → $DMG"
echo "sha256 : $SHA"
