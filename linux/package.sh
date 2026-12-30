#!/bin/bash
# Tests, builds and packages Clip50 on Linux. Needs Blood, Clang and ImageMagick, and the
# development files of libx11, libxfixes, libxtst, libxrandr, libcairo2, libpango1.0
# and libgdk-pixbuf-2.0.
# Usage: linux/package.sh OUTPUT_FOLDER
set -e
out=$(realpath "$1"); cd "$(dirname "$0")/.."
version=$(sed -n 's/^    version: "\(.*\)"/\1/p' package.blood)
arch=$(dpkg --print-architecture)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
root=$work/deb
mkdir -p "$root/DEBIAN" "$root/usr/bin" "$root/usr/share/applications" "$root/usr/share/icons/hicolor/256x256/apps"
blood test
blood build clip50.linux.main -o "$root/usr/bin/clip50"
# The .ico holds several sizes; the last one after sorting is the biggest.
convert clip50.ico "$work/icon-%d.png"
big=$(identify -format '%w %i\n' "$work"/icon-*.png | sort -n | tail -1 | cut -d' ' -f2)
convert "$big" -resize 256x256 "$root/usr/share/icons/hicolor/256x256/apps/clip50.png"
cp linux/clip50.desktop "$root/usr/share/applications/clip50.desktop"
cat > "$root/DEBIAN/control" <<EOF
Package: clip50
Version: $version
Architecture: $arch
Maintainer: Clip50
Section: utils
Priority: optional
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: libc6 (>= 2.34), libx11-6, libx11-xcb1, libxcb1, libxfixes3, libxtst6, libxrandr2, libcairo2, libpango-1.0-0, libpangocairo-1.0-0, libgdk-pixbuf-2.0-0, libglib2.0-0t64 | libglib2.0-0
Description: Clipboard history
 Remembers the last 50 texts, images and small files you copied.
EOF
chmod -R u=rwX,go=rX "$root"; chmod 755 "$root/usr/bin/clip50"
dpkg-deb --root-owner-group --build "$root" "$out/clip50_${version}_$arch.deb"
tar -C "$root" --owner=0 --group=0 -czf "$out/clip50-$version-linux-$arch.tar.gz" usr
