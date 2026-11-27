#!/bin/sh
# Désinstalle « The Curse of the Depths » (installé par install.sh) pour l'utilisateur courant.
# N'enlève QUE ce que l'installeur a posé (binaire, lanceur, icônes). Ne touche pas aux sauvegardes
# du jeu (user://, gérées par Godot) — elles restent intactes.
set -eu

APP_ID="the-curse-of-the-depths"
DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

rm -f "$DATA_HOME/applications/$APP_ID.desktop"
rm -rf "$DATA_HOME/$APP_ID"
for d in "$DATA_HOME"/icons/hicolor/*/apps; do
	[ -d "$d" ] && rm -f "$d/$APP_ID.png"
done

if command -v update-desktop-database >/dev/null 2>&1; then
	update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
	gtk-update-icon-cache -f -t "$DATA_HOME/icons/hicolor" >/dev/null 2>&1 || true
fi

echo "Désinstallé : The Curse of the Depths (les sauvegardes du jeu sont conservées)."
