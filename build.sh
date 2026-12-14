#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=Crosswall.app/Contents
mkdir -p "$app/MacOS" "$app/Resources/Menu"
export MACOSX_DEPLOYMENT_TARGET=14.0
swiftc -target "$(uname -m)-apple-macosx14.0" -O -module-cache-path "${TMPDIR:-/tmp}/crosswall-modules" Sources/*.swift Tests/Checks.swift -o "$app/MacOS/Crosswall.new"
mv "$app/MacOS/Crosswall.new" "$app/MacOS/Crosswall"
cp Info.plist "$app/"
cp Crosswall.icns "$app/Resources/"
cp Menu/*.html Menu/*.js Menu/menu.css "$app/Resources/Menu/"
# Optional local wallpaper overrides stay outside version control.
if [[ -f Menu/local.css ]]; then
    cat Menu/local.css >> "$app/Resources/Menu/menu.css"
    for image in Menu/*.png; do
        if [[ -f "$image" ]]; then cp "$image" "$app/Resources/Menu/"; fi
    done
fi
codesign --force --sign - Crosswall.app
