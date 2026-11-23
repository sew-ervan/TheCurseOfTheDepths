#!/usr/bin/env bash
# ============================================================
#  Build LINUX de The Curse of the Depths
#  À LANCER SUR LINUX (WSL, machine virtuelle, ou PC Linux) — pas sur Windows.
#
#  Prérequis (Debian / Ubuntu) :
#      sudo apt update
#      sudo apt install build-essential libsfml-dev
#  (SFML 2.5/2.6 du dépôt convient : le code utilise l'API SFML 2.x.)
#
#  Usage :  bash build-linux.sh
#  Résultat : ./TheCurseOfTheDepths   (binaire ELF natif Linux)
# ============================================================
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
mkdir -p obj-linux

CXX="${CXX:-g++}"
CXXFLAGS="-std=c++17 -O2 -DNDEBUG"
# Pas de -mwindows / -lsfml-main / windres : ce sont des éléments propres à Windows.
LIBS="-lsfml-graphics -lsfml-window -lsfml-system -lsfml-audio"

# SFML_ROOT (optionnel) : si défini, on utilise une SFML installée dans ce préfixe
# (utile quand la SFML du système est en 3.x alors que le code vise l'API 2.x).
EXTRA=""
if [ -n "${SFML_ROOT:-}" ]; then
  EXTRA="-I${SFML_ROOT}/include -L${SFML_ROOT}/lib -Wl,-rpath,${SFML_ROOT}/lib"
  echo "  (SFML perso : ${SFML_ROOT})"
fi

for f in src/*.cpp; do
  obj="obj-linux/$(basename "${f%.cpp}").o"
  if [ "$f" -nt "$obj" ] || [ ! -f "$obj" ]; then
    echo "  Compilation $f"
    "$CXX" $CXXFLAGS $EXTRA -c "$f" -o "$obj"
  fi
done

echo "  Liaison TheCurseOfTheDepths"
"$CXX" obj-linux/*.o -o TheCurseOfTheDepths $EXTRA $LIBS
echo "BUILD LINUX OK -> ./TheCurseOfTheDepths"
echo "Lancement : ./TheCurseOfTheDepths   (garder le dossier assets/ à côté du binaire)"
