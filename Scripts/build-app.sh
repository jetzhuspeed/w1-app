#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="build/w.1.app"

# Release ships a universal binary (Apple Silicon + Intel); debug stays native for fast iteration.
if [ "$CONFIG" = "release" ]; then
  swift build -c "$CONFIG" --arch arm64 --arch x86_64
  BIN="$(swift build -c "$CONFIG" --arch arm64 --arch x86_64 --show-bin-path)/w1"
else
  swift build -c "$CONFIG"
  BIN="$(swift build -c "$CONFIG" --show-bin-path)/w1"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/w1"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp HELP.md "$APP/Contents/Resources/HELP.md"
mkdir -p "$APP/Contents/Resources/en.lproj"
cp HELP.md "$APP/Contents/Resources/en.lproj/HELP.md"
for lproj in Resources/Localizations/*.lproj; do
  name="$(basename "$lproj")"
  mkdir -p "$APP/Contents/Resources/$name"
  cp "$lproj/Localizable.strings" "$APP/Contents/Resources/$name/Localizable.strings"
  cp "$lproj/HELP.md" "$APP/Contents/Resources/$name/HELP.md"
done

if [ ! -f Resources/AppIcon.icns ]; then
  ./Scripts/make-icon.sh
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

xattr -cr "$APP" 2>/dev/null
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "Built $APP"