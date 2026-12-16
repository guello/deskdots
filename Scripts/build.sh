#!/usr/bin/env bash
#
# Build Deskdots.app into .build/Deskdots.app.
# --tune adds the internal Tune window. --install copies the app to /Applications and opens it.
# Usage: Scripts/build.sh [--tune] [--install]

set -euo pipefail
cd "$(dirname "$0")/.."

install=false
flags=(-c release)
for argument in "$@"; do
  case $argument in
    --tune) flags+=(-Xswiftc -DTUNING) ;;
    --install) install=true ;;
    *)
      echo "Unknown option: $argument" >&2
      exit 1
      ;;
  esac
done

swift build "${flags[@]}"
app=.build/Deskdots.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build "${flags[@]}" --show-bin-path)/Deskdots" "$app/Contents/MacOS/Deskdots"
strip -S "$app/Contents/MacOS/Deskdots"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/Assets.car "$app/Contents/Resources/"
identity=-
if security find-certificate -c 'Deskdots Local Signing' >/dev/null 2>&1; then
  identity='Deskdots Local Signing'
fi
codesign --force --options runtime --sign "$identity" "$app"

if $install; then
  osascript -e 'quit app id "dev.guello.deskdots"' 2>/dev/null || true
  for _ in {1..50}; do
    pgrep -f "Deskdots.app/Contents/MacOS/Deskdots" >/dev/null || break
    sleep 0.1
  done
  if pgrep -f "Deskdots.app/Contents/MacOS/Deskdots" >/dev/null; then
    echo "Deskdots did not quit. Quit it and run the script again." >&2
    exit 1
  fi
  rm -rf /Applications/Deskdots.app
  ditto "$app" /Applications/Deskdots.app
  open /Applications/Deskdots.app
fi
