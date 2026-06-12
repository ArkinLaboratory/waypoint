#!/bin/zsh
# Build Waypoint.app from the Swift package.
set -e
cd "$(dirname "$0")"

swift build -c release

APP="build/Waypoint.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp ".build/release/Waypoint" "$APP/Contents/MacOS/Waypoint"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Waypoint</string>
    <key>CFBundleIdentifier</key>
    <string>lab.arkin.waypoint</string>
    <key>CFBundleName</key>
    <string>Waypoint</string>
    <key>CFBundleDisplayName</key>
    <string>Waypoint</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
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
PLIST

codesign --force --deep --sign - "$APP"

echo ""
echo "Built $APP"
echo "  Run it:        open \"$APP\""
echo "  Install it:    cp -R \"$APP\" /Applications/"
