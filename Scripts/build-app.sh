#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="build/w.1.app"

swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/w1"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/w1"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp HELP.md "$APP/Contents/Resources/HELP.md"
mkdir -p "$APP/Contents/Resources/en.lproj" "$APP/Contents/Resources/zh-Hans.lproj"
cp HELP.md "$APP/Contents/Resources/en.lproj/HELP.md"
cp Resources/Localizations/zh-Hans.lproj/Localizable.strings "$APP/Contents/Resources/zh-Hans.lproj/Localizable.strings"
cp Resources/Localizations/zh-Hans.lproj/HELP.md "$APP/Contents/Resources/zh-Hans.lproj/HELP.md"

if [ ! -f Resources/AppIcon.icns ]; then
  ./Scripts/make-icon.sh
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

codesign --force --sign - "$APP" >/dev/null 2>&1
echo "Built $APP"