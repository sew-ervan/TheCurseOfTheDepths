#!/usr/bin/env bash
# Construit le paquet .deb. A LANCER SUR LINUX (Debian/Ubuntu) apres avoir compile
# le binaire Linux : `make` avec libsfml-dev installe (sudo apt install libsfml-dev g++ make).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/packaging/deb"

# 1. Binaire Linux (ELF) -> /usr/games/forsaken-depths
if [ ! -f "$ROOT/ForsakenDepthsV1" ]; then
  echo "Erreur: binaire Linux 'ForsakenDepthsV1' introuvable. Compile d'abord avec 'make' sur Linux." >&2
  exit 1
fi
install -Dm755 "$ROOT/ForsakenDepthsV1" "$PKG/usr/games/forsaken-depths"

# 2. Assets -> /usr/share/forsaken-depths/assets
rm -rf "$PKG/usr/share/forsaken-depths/assets"
cp -r "$ROOT/assets" "$PKG/usr/share/forsaken-depths/assets"

# 3. Construction du paquet
dpkg-deb --build --root-owner-group "$PKG" "$ROOT/forsaken-depths_0.8.0_amd64.deb"
echo "Paquet cree : forsaken-depths_0.8.0_amd64.deb"
