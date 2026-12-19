#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"

# Release ships a universal binary (Apple Silicon + Intel); debug stays native for fast iteration.
if [ "$CONFIG" = "release" ]; then
  swift build -c "$CONFIG" --arch arm64 --arch x86_64
  BIN="$(swift build -c "$CONFIG" --arch arm64 --arch x86_64 --show-bin-path)/w1"
  # ~/Documents is a file-provider domain (OneDrive): it stamps com.apple.provenance
  # on every file, which Developer ID codesign rejects. Assemble and sign outside it.
  WORK="$HOME/w1-build"
else
  swift build -c "$CONFIG"
  BIN="$(swift build -c "$CONFIG" --show-bin-path)/w1"
  WORK="build"
fi
APP="$WORK/w.1.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
ditto --noextattr --noqtn "$BIN" "$APP/Contents/MacOS/w1"
ditto --noextattr --noqtn Resources/Info.plist "$APP/Contents/Info.plist"
ditto --noextattr --noqtn HELP.md "$APP/Contents/Resources/HELP.md"
mkdir -p "$APP/Contents/Resources/en.lproj"
ditto --noextattr --noqtn HELP.md "$APP/Contents/Resources/en.lproj/HELP.md"
for lproj in Resources/Localizations/*.lproj; do
  name="$(basename "$lproj")"
  mkdir -p "$APP/Contents/Resources/$name"
  ditto --noextattr --noqtn "$lproj/Localizable.strings" "$APP/Contents/Resources/$name/Localizable.strings"
  ditto --noextattr --noqtn "$lproj/HELP.md" "$APP/Contents/Resources/$name/HELP.md"
done

if [ ! -f Resources/AppIcon.icns ]; then
  ./Scripts/make-icon.sh
fi
ditto --noextattr --noqtn Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

xattr -cr "$APP" 2>/dev/null
if [ "$CONFIG" = "release" ]; then
  # Hardened runtime + timestamp are required for notarization.
  codesign --force --options runtime --timestamp \
    --sign "Developer ID Application: Junxian Zhu (FYBSAC9N65)" "$APP"
  codesign --verify --strict "$APP"
  rm -rf build/w.1.app
  ditto --noextattr --noqtn "$APP" build/w.1.app
  echo "Signed $APP (clean, for notarization/zip)"
fi
echo "Built build/w.1.app"