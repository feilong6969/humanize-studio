#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
APP="dist/AutoTyper.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -parse-as-library -O -framework SwiftUI -framework AppKit -framework ApplicationServices \
  autotyper/AutoTyper.swift -o "$APP/Contents/MacOS/AutoTyper"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AutoTyper</string>
<key>CFBundleIdentifier</key><string>dev.feilong.autotyper</string>
<key>CFBundleName</key><string>AutoTyper</string>
<key>CFBundleDisplayName</key><string>AutoTyper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppleEventsUsageDescription</key><string>AutoTyper uses Accessibility to type text at your request.</string>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP"
echo "Built $APP"
