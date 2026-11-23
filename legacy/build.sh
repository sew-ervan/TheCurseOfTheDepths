#!/usr/bin/env bash
# Script de compilation de secours (contourne un souci de TMP dans certains shells).
# Usage : bash build.sh
# La compilation "officielle" reste le Makefile (make) sur une installation MSYS2 standard.
set -e
export PATH="/c/msys64/ucrt64/bin:/c/msys64/usr/bin:$PATH"
ROOT="$(cd "$(dirname "$0")" && pwd)"
WTMP="$(cygpath -w "$ROOT/.tmp")"
mkdir -p "$ROOT/obj" "$ROOT/.tmp"
cd "$ROOT"

CXXFLAGS="-std=c++17 -Wall -Wextra -O2 -DNDEBUG -flto"
# -mwindows : pas de fenêtre console ; -lsfml-main : pont WinMain -> main ; -flto requis au lien
LDFLAGS="-mwindows -flto"
LIBS="-lsfml-main -lsfml-graphics -lsfml-window -lsfml-system -lsfml-audio"

for f in src/*.cpp; do
  obj="obj/$(basename "${f%.cpp}").o"
  if [ "$f" -nt "$obj" ] || [ ! -f "$obj" ]; then
    echo "  Compilation $f"
    TMP="$WTMP" TEMP="$WTMP" g++ $CXXFLAGS -c "$f" -o "$obj"
  fi
done

# Ressource Windows (icone + metadonnees de version) -> obj/app_res.o
if [ -f app.rc ] && { [ app.rc -nt obj/app_res.o ] || [ assets/icon.ico -nt obj/app_res.o ] || [ ! -f obj/app_res.o ]; }; then
  echo "  Ressource Windows (icone + version)"
  TMP="$WTMP" TEMP="$WTMP" windres app.rc -O coff -o obj/app_res.o
fi

echo "  Liaison TheCurseOfTheDepths.exe"
TMP="$WTMP" TEMP="$WTMP" g++ obj/*.o -o TheCurseOfTheDepths $LDFLAGS $LIBS
echo "BUILD OK"
