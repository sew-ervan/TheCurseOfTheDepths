#!/usr/bin/env bash
# ============================================================
#  Paquet LINUX autonome de The Curse of the Depths (pour itch.io)
#  À LANCER SUR LINUX (WSL / VM / PC Linux).
#
#  Produit : release/TheCurseOfTheDepths-linux.tar.gz
#    -> binaire + bibliothèques SFML embarquées (lib/) + assets
#    -> le joueur extrait et lance, sans rien installer.
#
#  Prérequis : SFML 2.6 compilée dans $SFML_ROOT (défaut ~/sfml26)
#  et le jeu compilé (sinon ce script lance build-linux.sh).
#  Usage :  SFML_ROOT=$HOME/sfml26 bash package-linux.sh
# ============================================================
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
SFML_ROOT="${SFML_ROOT:-$HOME/sfml26}"

WORK="$(mktemp -d)"
PKG="$WORK/TheCurseOfTheDepths"
mkdir -p "$PKG/lib"

# 1. Compiler si nécessaire
if ! ls obj-linux/*.o >/dev/null 2>&1; then
  echo "== Compilation du jeu (build-linux.sh) =="
  SFML_ROOT="$SFML_ROOT" bash build-linux.sh
fi

# 2. Relier le binaire avec un rpath PORTABLE ($ORIGIN/lib).
#    --disable-new-dtags -> DT_RPATH (transitif) : toutes les libs du bundle sont trouvées.
echo "== Lien portable du binaire =="
g++ obj-linux/*.o -o "$PKG/TheCurseOfTheDepths" \
  -L"$SFML_ROOT/lib" -Wl,--disable-new-dtags -Wl,-rpath,'$ORIGIN/lib' \
  -lsfml-graphics -lsfml-window -lsfml-system -lsfml-audio
chmod +x "$PKG/TheCurseOfTheDepths"

# 3. Embarquer les .so nécessaires (sauf les libs SYSTÈME du poste hôte :
#    glibc, pilotes GL, X11/Wayland, backends audio... qui doivent venir du système).
echo "== Bundle des bibliothèques =="
LD_LIBRARY_PATH="$SFML_ROOT/lib" ldd "$PKG/TheCurseOfTheDepths" \
  | awk '{print $3}' | grep -E '^/' | sort -u | while read -r lib; do
  base="$(basename "$lib")"
  case "$base" in
    ld-linux*|libc.so*|libm.so*|libpthread*|libdl.so*|librt.so*|libresolv*) ;;
    libGL*|libGLX*|libGLdispatch*|libOpenGL*|libEGL*|libglapi*|libgbm*|libdrm*|libGLU*) ;;
    libX*|libxcb*|libxshmfence*|libXau*|libXdmcp*|libxkbcommon*|libwayland*) ;;
    libasound*|libpulse*|libpipewire*|libjack*|libudev*|libsystemd*|libdbus*) ;;
    *) cp -L "$lib" "$PKG/lib/" ;;
  esac
done
echo "   $(ls "$PKG/lib" | wc -l) bibliothèques embarquées"

# 4. Assets (sans les fichiers "dev" nommés avec des espaces)
cp -r assets "$PKG/"
find "$PKG/assets" -maxdepth 2 -name '* *.png' -delete 2>/dev/null || true
rm -rf "$PKG/assets/sounds/_orig"   # backup dev des musiques -> pas distribué

# 5. README joueur + lanceur
[ -f README.txt ] && cp README.txt "$PKG/"
cat > "$PKG/jouer.sh" <<'EOF'
#!/usr/bin/env bash
# Lance le jeu (depuis n'importe quel dossier).
cd "$(dirname "$0")"
exec ./TheCurseOfTheDepths "$@"
EOF
chmod +x "$PKG/jouer.sh"

# 6. Archive .tar.gz dans release/
mkdir -p release
TARBALL="release/TheCurseOfTheDepths-linux.tar.gz"
rm -f "$TARBALL"
tar -C "$WORK" -czf "$TARBALL" TheCurseOfTheDepths
rm -rf "$WORK"

echo "PACKAGE LINUX OK -> $TARBALL"
ls -la "$TARBALL"
