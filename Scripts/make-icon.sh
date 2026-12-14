#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift Scripts/make-icon.swift
iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
echo "Generated Resources/AppIcon.icns"
