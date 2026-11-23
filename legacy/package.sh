#!/usr/bin/env bash
# Assemble un dossier de distribution autonome (portable) pour Windows.
# Usage : bash package.sh
# Resultat : release/TheCurseOfTheDepths/  (a zipper ensuite et a partager)
#
# Le dossier contient l'exe, TOUTES les DLL necessaires (fermeture transitive
# calculee avec objdump), les assets, le README et les credits. Aucun MSYS2
# requis sur la machine du joueur.
set -e
export PATH="/c/msys64/ucrt64/bin:$PATH"
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

UCRT="/c/msys64/ucrt64/bin"
EXE="TheCurseOfTheDepths.exe"
OUT="release/TheCurseOfTheDepths"

if [ ! -f "$EXE" ]; then echo "ERREUR : $EXE introuvable. Lancez d'abord 'bash build.sh'."; exit 1; fi

echo "== Nettoyage de $OUT =="
rm -rf "$OUT"
mkdir -p "$OUT"

echo "== Copie de l'executable et des donnees =="
cp "$EXE" "$OUT/"
cp -r assets "$OUT/"
[ -f README.txt ] && cp README.txt "$OUT/"

# Purge des assets "dev" non utilises a l'execution (gain de poids) :
# - les originaux de boss nommes avec des espaces (le jeu charge les versions Boss_3/4/5),
# - le logo source 2000px (deja transforme en icone embarquee dans l'exe).
find "$OUT/assets" -maxdepth 2 -name '* *.png' -delete 2>/dev/null || true
rm -rf "$OUT/assets/sounds/_orig"   # backup dev des musiques -> pas distribué

echo "== Calcul de la fermeture des DLL (objdump) =="
declare -A copied
copy_deps() {
  local file="$1"
  local deps
  deps=$(objdump -p "$file" 2>/dev/null | grep -i "DLL Name:" | sed -E 's/.*DLL Name: *//I' | tr -d '\r')
  local d
  for d in $deps; do
    if [ -f "$UCRT/$d" ] && [ -z "${copied[$d]:-}" ]; then
      copied[$d]=1
      cp "$UCRT/$d" "$OUT/"
      copy_deps "$UCRT/$d"   # recursif : dependances des dependances
    fi
  done
}
copy_deps "$EXE"

# OpenAL est charge par sfml-audio : on l'ajoute explicitement par securite.
[ -f "$UCRT/libopenal-1.dll" ] && cp -n "$UCRT/libopenal-1.dll" "$OUT/" 2>/dev/null || true

echo "== Contenu du paquet =="
ls -1 "$OUT" | sed 's/^/   /'
echo "   ($(ls "$OUT"/*.dll 2>/dev/null | wc -l) DLL, plus assets/)"
echo "PACKAGE OK -> $OUT"
echo "Zippez ce dossier (clic droit > Envoyer vers > Dossier compresse) pour le partager."
