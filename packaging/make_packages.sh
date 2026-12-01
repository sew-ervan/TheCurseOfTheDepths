#!/bin/sh
# Assemble des packages de distribution PROPRES (itch.io / Steam) à partir des builds exportés.
# Ne crée AUCUN compte, ne publie rien : prépare seulement les dossiers/zip à téléverser.
#   Prérequis : builds déjà exportés dans dist/windows/*.exe et dist/linux/*.x86_64.
#   Usage : depuis la racine du dépôt :  ./packaging/make_packages.sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
GAME="The Curse of the Depths"
PKG="$ROOT/dist/packages"
CREDITS="$ROOT/godot/assets/CREDITS.txt"
LICENSES="$ROOT/packaging/THIRD_PARTY_LICENSES.txt"

rm -rf "$PKG"
mkdir -p "$PKG/windows" "$PKG/linux"

# --- Windows : exe autonome (pck embarqué) + crédits + licences ---
WIN_EXE="$ROOT/dist/windows/$GAME.exe"
if [ -f "$WIN_EXE" ]; then
	cp "$WIN_EXE" "$PKG/windows/"
	cp "$CREDITS" "$PKG/windows/CREDITS.txt"
	cp "$LICENSES" "$PKG/windows/THIRD_PARTY_LICENSES.txt"
	echo "Windows : package prêt ($PKG/windows)"
else
	echo "ATTENTION : $WIN_EXE introuvable — exporte d'abord le build Windows." >&2
fi

# --- Linux : binaire + crédits + licences + lanceur (.desktop, icônes, install/uninstall) ---
LIN_BIN="$ROOT/dist/linux/$GAME.x86_64"
if [ -f "$LIN_BIN" ]; then
	cp "$LIN_BIN" "$PKG/linux/"
	chmod 0755 "$PKG/linux/$GAME.x86_64"
	cp "$CREDITS" "$PKG/linux/CREDITS.txt"
	cp "$LICENSES" "$PKG/linux/THIRD_PARTY_LICENSES.txt"
	# Lanceur de bureau (optionnel pour le joueur) : scripts + icônes hicolor.
	mkdir -p "$PKG/linux/launcher"
	cp "$ROOT/packaging/linux/install.sh" "$PKG/linux/launcher/"
	cp "$ROOT/packaging/linux/uninstall.sh" "$PKG/linux/launcher/"
	cp "$ROOT/packaging/linux/the-curse-of-the-depths.desktop" "$PKG/linux/launcher/"
	cp -r "$ROOT/packaging/linux/icon" "$PKG/linux/launcher/"
	chmod 0755 "$PKG/linux/launcher/install.sh" "$PKG/linux/launcher/uninstall.sh"
	echo "Linux : package prêt ($PKG/linux)"
else
	echo "ATTENTION : $LIN_BIN introuvable — exporte d'abord le build Linux." >&2
fi

# --- Zips (si l'outil est présent) : prêts à téléverser sur itch.io ---
if command -v zip >/dev/null 2>&1; then
	( cd "$PKG/windows" && zip -q -r "$PKG/the-curse-of-the-depths-windows.zip" . )
	( cd "$PKG/linux" && zip -q -r "$PKG/the-curse-of-the-depths-linux.zip" . )
	echo "Zips créés dans $PKG/ (prêts pour itch.io)."
else
	echo "zip absent : dossiers prêts dans $PKG/ (compresse-les à la main)."
fi

echo ""
echo "RAPPEL conformité : vérifie legal/THIRD_PARTY_LICENSES.md (ressources à licence"
echo "non confirmée) AVANT publication. Steam : Steam Direct (100\$) + Steamworks = ton compte."
