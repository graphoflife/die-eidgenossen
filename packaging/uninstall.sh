#!/bin/bash
# Removes the game again. Settings and saved games stay in ~/.local/share/godot/app_userdata/Die Eidgenossen
TO="$HOME/.local/share/die-eidgenossen"
rm -f "$HOME/.local/share/applications/die-eidgenossen.desktop" "$HOME/.local/share/icons/hicolor/256x256/apps/die-eidgenossen.png"
rm -f "$TO/DieEidgenossen.x86_64" "$TO/DieEidgenossen.pck" "$TO/LICENSE.txt" "$TO/CREDITS.md" "$TO/GODOT_LICENCES.txt" "$TO/uninstall.sh"
rmdir "$TO" && echo "Removed."
