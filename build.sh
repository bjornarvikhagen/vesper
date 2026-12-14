#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=Vesper.app/Contents
mkdir -p "$app/MacOS" "$app/Resources/Menu"
export MACOSX_DEPLOYMENT_TARGET=14.0
swiftc -target "$(uname -m)-apple-macosx14.0" -O -module-cache-path "${TMPDIR:-/tmp}/vesper-modules" Sources/*.swift Tests/Checks.swift -o "$app/MacOS/Vesper.new"
mv "$app/MacOS/Vesper.new" "$app/MacOS/Vesper"
cp Info.plist "$app/"
cp Vesper.icns "$app/Resources/"
cp Menu/*.html Menu/*.js Menu/menu.css "$app/Resources/Menu/"
# Optional local wallpaper overrides stay outside version control.
if [[ -f Menu/local.css ]]; then
    cat Menu/local.css >> "$app/Resources/Menu/menu.css"
    for image in Menu/*.png; do
        if [[ -f "$image" ]]; then cp "$image" "$app/Resources/Menu/"; fi
    done
fi
codesign --force --sign - Vesper.app
