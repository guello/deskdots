#!/usr/bin/env bash
#
# Compile Resources/AppIcon.icon into Resources/Assets.car and Resources/AppIcon.icns. Needs Xcode.
# Usage: Scripts/build-icon.sh

set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$work" --platform macosx --minimum-deployment-target 27.0 --app-icon AppIcon --output-partial-info-plist "$work/partial.plist" >/dev/null
cp "$work/Assets.car" "$work/AppIcon.icns" Resources/
