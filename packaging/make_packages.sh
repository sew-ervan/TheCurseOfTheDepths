#!/bin/sh
# Assemble des packages de distribution PROPRES (itch.io / Steam) à partir des builds exportés.
# Ne crée AUCUN compte, ne publie rien : prépare seulement les dossiers/zip à téléverser.
#   Prérequis : builds déjà exportés dans dist/windows/*.exe, dist/linux/*.x86_64 et dist/android/*.apk.
#   Usage : depuis la racine du dépôt :  ./packaging/make_packages.sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
GAME="The Curse of the Depths"
PKG="$ROOT/dist/packages"
CREDITS="$ROOT/godot/assets/CREDITS.txt"
LICENSES="$ROOT/packaging/THIRD_PARTY_LICENSES.txt"

# Version du jeu : source unique = project.godot (application/config/version).
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/godot/project.godot" | tr -d '\r')
[ -n "$VERSION" ] || VERSION="0.0.0"
echo "Version : $VERSION"

rm -rf "$PKG"
mkdir -p "$PKG/windows" "$PKG/linux"

# Fichier de version accessible, embarqué dans chaque package.
make_version_file() {
	printf '%s %s\n' "$GAME" "$VERSION" > "$1/VERSION.txt"
}

# --- Windows : exe autonome (pck embarqué) + crédits + licences ---
WIN_EXE="$ROOT/dist/windows/$GAME.exe"
if [ -f "$WIN_EXE" ]; then
	cp "$WIN_EXE" "$PKG/windows/"
	cp "$CREDITS" "$PKG/windows/CREDITS.txt"
	cp "$LICENSES" "$PKG/windows/THIRD_PARTY_LICENSES.txt"
	make_version_file "$PKG/windows"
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
	make_version_file "$PKG/linux"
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

# --- Android : APK (signature de DÉBOGAGE : essais sur appareil, pas pour une boutique) ---
APK="$ROOT/dist/android/TheCurseOfTheDepths.apk"
if [ -f "$APK" ]; then
	cp "$APK" "$PKG/the-curse-of-the-depths-$VERSION-android-debug.apk"
	echo "Android : APK prêt"
fi

# --- Zips (si l'outil est présent) : prêts à téléverser sur itch.io ---
if command -v zip >/dev/null 2>&1; then
	( cd "$PKG/windows" && zip -q -r "$PKG/the-curse-of-the-depths-$VERSION-windows.zip" . )
	( cd "$PKG/linux" && zip -q -r "$PKG/the-curse-of-the-depths-$VERSION-linux.zip" . )
	echo "Zips créés dans $PKG/ (prêts pour itch.io)."
elif python3 -c "pass" >/dev/null 2>&1; then
	# « command -v » ne suffit pas : sous Windows, python3 peut n'être qu'un raccourci vers le Store.
	# Sans « zip » : Python conserve les droits d'exécution du binaire Linux.
	for os in windows linux; do
		( cd "$PKG/$os" && python3 -m zipfile -c "$PKG/the-curse-of-the-depths-$VERSION-$os.zip" ./* )
	done
	echo "Zips créés dans $PKG/."
elif [ -x /c/Windows/System32/tar.exe ]; then
	# Windows sans zip ni Python : le tar intégré (bsdtar) écrit des zips, mais NTFS n'a pas de bit d'exécution.
	# On passe donc par un tar où les droits sont imposés (binaire et scripts en 0755), que bsdtar convertit.
	( cd "$PKG/windows" && /c/Windows/System32/tar.exe --format zip -cf "../the-curse-of-the-depths-$VERSION-windows.zip" * )
	( cd "$PKG/linux" \
		&& find . -mindepth 1 -type f ! -name "$GAME.x86_64" ! -name "*.sh" | sed 's#^\./##' > ../plain.lst \
		&& find . -mindepth 1 -type f \( -name "$GAME.x86_64" -o -name "*.sh" \) | sed 's#^\./##' > ../exec.lst \
		&& tar -cf ../linux.tar --owner=0 --group=0 --mode=0644 -T ../plain.lst \
		&& tar -rf ../linux.tar --owner=0 --group=0 --mode=0755 -T ../exec.lst )
	( cd "$PKG" && /c/Windows/System32/tar.exe --format zip -cf "the-curse-of-the-depths-$VERSION-linux.zip" @linux.tar && rm -f linux.tar plain.lst exec.lst )
	echo "Zips créés dans $PKG/ (tar de Windows)."
else
	echo "zip absent : dossiers prêts dans $PKG/ (compresse-les à la main ; archives versionnées produites séparément)."
fi

echo ""
echo "RAPPEL conformité : vérifie legal/THIRD_PARTY_LICENSES.md (ressources à licence"
echo "non confirmée) AVANT publication. Steam : Steam Direct (100\$) + Steamworks = ton compte."

# Sommes de contrôle des fichiers à téléverser.
if command -v sha256sum >/dev/null 2>&1; then
	( cd "$PKG" && sha256sum -b ./*.zip ./*.apk 2>/dev/null | sed 's# \*\./# *#' > SHA256SUMS.txt ) || true
	echo "SHA256SUMS.txt écrit."
fi
