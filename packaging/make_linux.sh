#!/bin/bash
# bash packaging/make_linux.sh   From build/linux to a package for Ubuntu, Debian and Mint and an archive for all others.
set -e
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
OUT="$PWD/build/out"; mkdir -p "$OUT"

A="build/tar/Game-of-the-Alps"; mkdir -p "$A"
cp build/linux/* packaging/install.sh packaging/uninstall.sh packaging/die-eidgenossen.desktop "$A/"
cp build/icon.png "$A/die-eidgenossen.png"
tar -czf "$OUT/Game-of-the-Alps-Linux.tar.gz" -C build/tar Game-of-the-Alps

D="build/deb"
mkdir -p "$D/DEBIAN" "$D/opt/die-eidgenossen" "$D/usr/bin" "$D/usr/share/applications" "$D/usr/share/icons/hicolor/256x256/apps"
cp build/linux/* "$D/opt/die-eidgenossen/"
chmod 755 "$D/opt/die-eidgenossen/DieEidgenossen.x86_64"
ln -sf /opt/die-eidgenossen/DieEidgenossen.x86_64 "$D/usr/bin/die-eidgenossen"
cp packaging/die-eidgenossen.desktop "$D/usr/share/applications/"
cp build/icon.png "$D/usr/share/icons/hicolor/256x256/apps/die-eidgenossen.png"
cat > "$D/DEBIAN/control" <<C
Package: die-eidgenossen
Version: $VERSION
Section: games
Priority: optional
Architecture: amd64
Maintainer: graphoflife <61831631+graphoflife@users.noreply.github.com>
Homepage: https://github.com/graphoflife/die-eidgenossen
Depends: libc6, libx11-6, libgl1, libvulkan1
Installed-Size: $(du -sk "$D/opt" | cut -f1)
Description: Adventures through old Switzerland
 A third-person open-world prototype, made with Godot.
C
dpkg-deb --root-owner-group -Zgzip --build "$D" "$OUT/Game-of-the-Alps-Linux.deb"
