#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
swift build -c release
app="$PWD/.build/macKAZZ.app"
mkdir -p "$app/Contents/MacOS"
cp Support/Info.plist "$app/Contents/Info.plist"
cp "$(swift build -c release --show-bin-path)/macKAZZ" "$app/Contents/MacOS/macKAZZ"
codesign --force --sign - "$app"
echo "App: $app"
