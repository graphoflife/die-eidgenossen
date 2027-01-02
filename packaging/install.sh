#!/bin/bash
# Installs the game for the person who runs this, without administrator rights.
# bash install.sh   Remove it again with: bash ~/.local/share/die-eidgenossen/uninstall.sh
set -e
FROM="$(cd "$(dirname "$0")" && pwd)"
TO="$HOME/.local/share/die-eidgenossen"
MENU="$HOME/.local/share/applications"
ICONS="$HOME/.local/share/icons/hicolor/256x256/apps"
mkdir -p "$TO" "$MENU" "$ICONS"
cp "$FROM"/DieEidgenossen.x86_64 "$FROM"/DieEidgenossen.pck "$FROM"/LICENSE.txt "$FROM"/CREDITS.md "$FROM"/GODOT_LICENCES.txt "$FROM"/uninstall.sh "$TO/"
chmod +x "$TO/DieEidgenossen.x86_64"
cp "$FROM/die-eidgenossen.png" "$ICONS/die-eidgenossen.png"
sed "s|/usr/bin/die-eidgenossen|\"$TO/DieEidgenossen.x86_64\"|" "$FROM/die-eidgenossen.desktop" > "$MENU/die-eidgenossen.desktop"
echo "Installed. You find \"Game of the Alps\" in your menu of programs."
