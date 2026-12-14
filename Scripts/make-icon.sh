#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

SRC="Resources/icon-source.png"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Pad to square with the logo background color, then upscale to 1024.
sips --padToHeightWidth 230 230 --padColor 1D1D1F "$SRC" --out "$WORK/square.png" >/dev/null
sips -z 1024 1024 "$WORK/square.png" --out "$WORK/icon_1024.png" >/dev/null

ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$WORK/icon_1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" "$WORK/icon_1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
echo "Generated Resources/AppIcon.icns"