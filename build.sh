#!/bin/sh
# Builds the app, installs it to ~/Applications and starts it. With --dmg it only writes the disk image for a release to dist.
set -e
cd "$(dirname "$0")"
version=0.1.3
swift build -c release -Xswiftc -gnone
app="dist/Claude Usage Bar.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/ClaudeUsageBar "$app/Contents/MacOS/"
strip -x "$app/Contents/MacOS/ClaudeUsageBar"
# swift build records the deployment target as SDK, and macOS then draws the old window style with square corners.
vtool -set-build-version macos 14.0 "$(xcrun --show-sdk-version)" -replace -output "$app/Contents/MacOS/ClaudeUsageBar" "$app/Contents/MacOS/ClaudeUsageBar"
cp statusline.sh LICENSE "$app/Contents/Resources/"
# Full paths: actool runs in a background service that can still be in the folder of another build.
xcrun actool "$PWD/Icon/AppIcon.icon" --compile "$PWD/$app/Contents/Resources" --platform macosx --minimum-deployment-target 14.0 \
  --app-icon AppIcon --output-partial-info-plist "$PWD/.build/icon.plist" --output-format human-readable-text --errors --warnings
test -f "$app/Contents/Resources/Assets.car" # actool can write nothing and still exit 0
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.github.dub76.claude-usage-bar</string>
  <key>CFBundleName</key><string>Claude Usage Bar</string>
  <key>CFBundleExecutable</key><string>ClaudeUsageBar</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>4</string>
  <key>CFBundleDevelopmentRegion</key><string>de</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --options runtime --sign - "$app"
if [ "$1" = --dmg ]; then
  stage=$(mktemp -d)
  ditto "$app" "$stage/Claude Usage Bar.app"
  ln -s /Applications "$stage/Applications"
  dmg="Claude-Usage-Bar-$version-arm64.dmg"
  hdiutil create -quiet -ov -volname "Claude Usage Bar" -srcfolder "$stage" -format UDZO "dist/$dmg"
  (cd dist && shasum -a 256 "$dmg" > "$dmg.sha256")
  exit
fi
pkill -x ClaudeUsageBar || true
mkdir -p "$HOME/Applications"
ditto "$app" "$HOME/Applications/Claude Usage Bar.app"
open "$HOME/Applications/Claude Usage Bar.app"
