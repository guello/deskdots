#!/usr/bin/env bash
#
# Build Desktops.app into .build/Desktops.app, and with --install copy it to ~/Applications and open it.
# Usage: scripts/build.sh [--install]

set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
app=.build/Desktops.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Desktops" "$app/Contents/MacOS/Desktops"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
identity=-
if security find-certificate -c 'Desktops Local Signing' >/dev/null 2>&1; then
  identity='Desktops Local Signing'
fi
codesign --force --sign "$identity" --identifier dev.guello.desktops "$app"

if [[ ${1:-} == --install ]]; then
  osascript -e 'quit app id "dev.guello.desktops"' 2>/dev/null || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Desktops.app"
  ditto "$app" "$HOME/Applications/Desktops.app"
  open "$HOME/Applications/Desktops.app"
fi
