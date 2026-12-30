#!/bin/bash
# Tests Clip50 and builds Clip50.app for both Apple silicon and Intel. Needs Blood and Xcode's
# command line tools, on a Mac with an Apple chip.
# Usage: mac/package.sh OUTPUT_FOLDER
set -euo pipefail
mkdir -p "$1"; out=$(cd "$1" && pwd); cd "$(dirname "$0")/.."
version=$(sed -n 's/^    version: "\(.*\)"/\1/p' package.blood)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
app=$work/Clip50.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/clip50.iconset"
export MACOSX_DEPLOYMENT_TARGET=15.0
blood test
blood build clip50.mac.main --target macos-arm64 -o "$work/arm64"
blood build clip50.mac.main --target macos-x64 -o "$work/x64"
lipo -create "$work/arm64" "$work/x64" -output "$app/Contents/MacOS/Clip50"
for size in 16 32 128 256 512; do
  sips -z $size $size mac/clip50.png --out "$work/clip50.iconset/icon_${size}x$size.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) mac/clip50.png --out "$work/clip50.iconset/icon_${size}x$size@2x.png" >/dev/null
done
iconutil -c icns "$work/clip50.iconset" -o "$app/Contents/Resources/clip50.icns"
sed "s/VERSION/$version/" mac/Info.plist > "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
# Signed without an Apple developer account: macOS asks the user to confirm the first start.
codesign --force --sign - "$app"
codesign --verify --strict "$app"
lipo -archs "$app/Contents/MacOS/Clip50"
ditto -c -k --keepParent "$app" "$out/Clip50-$version-mac.zip"
