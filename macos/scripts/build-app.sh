#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$MACOS_DIR/dist"
APP_BUNDLE="$DIST_DIR/WaitDhikr.app"

echo "Building WaitDhikr (release)..."
cd "$MACOS_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/WaitDhikr"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/WaitDhikr"
chmod +x "$APP_BUNDLE/Contents/MacOS/WaitDhikr"

# Generate artistic AppIcon.icns
ICONSET_DIR="$DIST_DIR/AppIcon.iconset"
if swift "$SCRIPT_DIR/generate-icon.swift" "$ICONSET_DIR" >/dev/null 2>&1; then
  iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns" >/dev/null 2>&1 || true
  rm -rf "$ICONSET_DIR"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>WaitDhikr</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>dev.waitdhikr.macos</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>WaitDhikr</string>
  <key>CFBundleDisplayName</key>
  <string>WaitDhikr</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

# Sign with CODESIGN_IDENTITY (e.g. "Developer ID Application: ...") if provided so macOS preserves Accessibility across rebuilds
SIGN_ID="${CODESIGN_IDENTITY:--}"
codesign --force --deep --sign "$SIGN_ID" "$APP_BUNDLE" >/dev/null 2>&1 || true

# Also package a clean drag-to-Applications DMG for easy sharing
DMG_STAGING="$DIST_DIR/dmg-staging"
DMG_PATH="$DIST_DIR/WaitDhikr.dmg"
rm -rf "$DMG_STAGING" "$DMG_PATH"
mkdir -p "$DMG_STAGING"
cp -R "$APP_BUNDLE" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
cat > "$DMG_STAGING/README-FIRST.txt" << 'DMGREADME'
WaitDhikr — Unsigned BuildGood Hackathon Preview
================================================
100% open-source SwiftUI app (~10 files, 0 network calls, 0 telemetry).
Source code: https://github.com/arberkryeziu/waitdhikr

First launch (unsigned preview while Apple Developer notarization is pending):
1. Drag WaitDhikr.app into Applications.
2. Open Terminal and run once:
   xattr -cr /Applications/WaitDhikr.app
3. Open WaitDhikr from Applications (or Right-Click -> Open).

Prefer building from source in 4 seconds (no Gatekeeper prompt)?
   git clone https://github.com/arberkryeziu/waitdhikr.git
   cd waitdhikr/macos && ./scripts/build-app.sh && open dist/WaitDhikr.app
DMGREADME
hdiutil create -volname "WaitDhikr" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG_PATH" >/dev/null 2>&1 || true
rm -rf "$DMG_STAGING"

echo "Packaged: $APP_BUNDLE"
[ -f "$DMG_PATH" ] && echo "DMG ready: $DMG_PATH"
echo "Run with: open \"$APP_BUNDLE\""
