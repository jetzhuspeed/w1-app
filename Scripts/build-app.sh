#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"

# Release ships a universal binary (Apple Silicon + Intel); debug stays native for fast iteration.
if [ "$CONFIG" = "release" ] || [ "$CONFIG" = "mas" ]; then
  swift build -c release --arch arm64 --arch x86_64
  BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/w1"
  # ~/Documents is a file-provider domain (OneDrive): it stamps com.apple.provenance
  # on every file, which Developer ID codesign rejects. Assemble and sign outside it.
  WORK="$HOME/w1-build"
  if [ "$CONFIG" = "mas" ]; then WORK="$HOME/w1-build-mas"; fi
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
elif [ "$CONFIG" = "mas" ]; then
  if [ -f Resources/embedded.provisionprofile ]; then
    ditto --noextattr --noqtn Resources/embedded.provisionprofile "$APP/Contents/embedded.provisionprofile"
  fi
  IDENTITY="${MAS_SIGN_IDENTITY:-Apple Distribution: Junxian Zhu (FYBSAC9N65)}"
  ENT="Resources/w1-mas.entitlements"
  if [ -f "$APP/Contents/embedded.provisionprofile" ]; then
    # App Store signatures carry the profile's application/team identifiers.
    PROF="$(mktemp)"
    security cms -D -i "$APP/Contents/embedded.provisionprofile" > "$PROF"
    APPID="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.application-identifier' "$PROF")"
    TEAM="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.developer.team-identifier' "$PROF")"
    rm -f "$PROF"
    ENT="$(mktemp /tmp/w1-entitlements.XXXXXX)"
    cp Resources/w1-mas.entitlements "$ENT"
    /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $APPID" "$ENT"
    /usr/libexec/PlistBuddy -c "Add :com.apple.developer.team-identifier string $TEAM" "$ENT"
  fi
  if security find-identity -v -p codesigning | grep -qF "$IDENTITY"; then
    codesign --force --options runtime --timestamp \
      --entitlements "$ENT" --sign "$IDENTITY" "$APP"
    INSTALL_ID="${MAS_INSTALL_IDENTITY:-3rd Party Mac Developer Installer: Junxian Zhu (FYBSAC9N65)}"
    if security find-identity -v | grep -qF "$INSTALL_ID"; then
      productbuild --component "$APP" /Applications --sign "$INSTALL_ID" build/w.1-mas.pkg
      echo "Built build/w.1-mas.pkg (for Transporter upload)"
    else
      echo "No installer identity '$INSTALL_ID'; skipped pkg (app only)."
    fi
  else
    # No Apple Distribution cert yet: ad-hoc signature so the sandbox can be
    # exercised locally. Such a build cannot be uploaded to App Store Connect.
    echo "No '$IDENTITY' in keychain; ad-hoc signing for LOCAL TESTING only."
    codesign --force --options runtime --entitlements Resources/w1-mas.entitlements --sign - "$APP"
  fi
  [ "$ENT" = "Resources/w1-mas.entitlements" ] || rm -f "$ENT"
  codesign --verify --strict "$APP"
  rm -rf build/w.1-mas.app
  ditto --noextattr --noqtn "$APP" build/w.1-mas.app
  echo "Signed $APP (sandboxed MAS flavor)"
fi
if [ "$CONFIG" = "mas" ]; then
  echo "Built build/w.1-mas.app"
else
  echo "Built build/w.1.app"
fi