#!/bin/sh
# Builds the app, installs it to ~/Applications and starts it.
set -e
cd "$(dirname "$0")"
swift build -c release
app="dist/Claude Usage Bar.app"
mkdir -p "$app/Contents/MacOS"
cp .build/release/ClaudeUsageBar "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>de.r3d42.ClaudeUsageBar</string>
  <key>CFBundleName</key><string>Claude Usage Bar</string>
  <key>CFBundleExecutable</key><string>ClaudeUsageBar</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleDevelopmentRegion</key><string>de</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$app"
pkill -x ClaudeUsageBar || true
mkdir -p "$HOME/Applications"
ditto "$app" "$HOME/Applications/Claude Usage Bar.app"
open "$HOME/Applications/Claude Usage Bar.app"
