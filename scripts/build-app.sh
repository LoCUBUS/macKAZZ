#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
swift package clean
swift build -c release
app="$PWD/.build/macKAZZ.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Support/Info.plist "$app/Contents/Info.plist"
build_dir="$(swift build -c release --show-bin-path)"
cp "$build_dir/macKAZZ" "$app/Contents/MacOS/macKAZZ"
rm -rf "$app/Contents/Resources/macKAZZ_CatCore.bundle"
ditto "$build_dir/macKAZZ_CatCore.bundle" "$app/Contents/Resources/macKAZZ_CatCore.bundle"
codesign --force --sign - "$app"
echo "App: $app"
