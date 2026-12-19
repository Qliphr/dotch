#!/bin/bash
# Compile Dotch et produit build/Dotch.app (signature ad hoc).
set -euo pipefail
cd "$(dirname "$0")"

VERSION=$(cat VERSION)
BUILD_NUMBER=${BUILD_NUMBER:-1}

swift build -c release

# Icône de l'app, régénérée seulement si la mascotte ou le script a changé.
if [ ! -f Resources/AppIcon.icns ] || [ Sources/Dotch/Mascot.swift -nt Resources/AppIcon.icns ] \
   || [ Sources/Dotch/AppIconArt.swift -nt Resources/AppIcon.icns ] \
   || [ Scripts/make-icon/main.swift -nt Resources/AppIcon.icns ]; then
    TMP=$(mktemp -d)
    swiftc -O Scripts/make-icon/main.swift Sources/Dotch/Mascot.swift Sources/Dotch/AppIconArt.swift -o "$TMP/make-icon"
    "$TMP/make-icon" "$TMP/AppIcon.iconset"
    mkdir -p Resources
    iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
    rm -rf "$TMP"
fi

APP=build/Dotch.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Dotch "$APP/Contents/MacOS/Dotch"
# Retire les symboles de débogage : ils contiennent les chemins complets de la machine
# qui compile (ex. /Users/<nom>/...). Rien de personnel ne doit partir dans l'app.
strip -S -x "$APP/Contents/MacOS/Dotch"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>dev.dotch.app</string>
    <key>CFBundleName</key><string>Dotch</string>
    <key>CFBundleExecutable</key><string>Dotch</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSAppSleepDisabled</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP" >/dev/null
echo "OK → $APP (v$VERSION)"
