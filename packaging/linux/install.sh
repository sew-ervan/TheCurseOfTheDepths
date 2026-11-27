#!/bin/sh
# Installe « The Curse of the Depths » pour l'utilisateur courant, selon la norme XDG.
# AUCUN droit root requis, AUCUN chemin codé en dur : tout est résolu à l'exécution.
#   Usage :  ./install.sh                       (détecte le binaire automatiquement)
#            ./install.sh /chemin/vers/jeu.x86_64
#            GAME_BIN=/chemin/jeu.x86_64 ./install.sh
set -eu

APP_ID="the-curse-of-the-depths"
APP_NAME="The Curse of the Depths"
COMMENT="Roguelite dark fantasy — survis aux profondeurs maudites"

# Dossier de CE script (résolu proprement, pas de chemin absolu propre à une machine).
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# Emplacements XDG (valeurs par défaut si les variables ne sont pas définies).
DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
APP_DIR="$DATA_HOME/$APP_ID"
ICON_BASE="$DATA_HOME/icons/hicolor"
DESKTOP_DIR="$DATA_HOME/applications"
DESKTOP_FILE="$DESKTOP_DIR/$APP_ID.desktop"

# 1) Localiser le binaire du jeu : $GAME_BIN, puis 1er argument, puis à côté du script,
#    puis le dossier de distribution habituel (dist/linux).
find_bin() {
	if [ -n "${GAME_BIN:-}" ] && [ -f "$GAME_BIN" ]; then printf '%s' "$GAME_BIN"; return 0; fi
	if [ "$#" -ge 1 ] && [ -f "$1" ]; then printf '%s' "$1"; return 0; fi
	for c in "$SCRIPT_DIR"/*.x86_64 "$SCRIPT_DIR"/../*.x86_64 \
		"$SCRIPT_DIR"/../../dist/linux/*.x86_64 "$SCRIPT_DIR"/../dist/linux/*.x86_64; do
		[ -f "$c" ] && { printf '%s' "$c"; return 0; }
	done
	return 1
}
if ! BIN=$(find_bin "$@"); then
	echo "Binaire introuvable. Donne son chemin :" >&2
	echo "  ./install.sh '/chemin/vers/The Curse of the Depths.x86_64'" >&2
	exit 1
fi
# Chemin absolu du binaire source (gère les espaces du nom).
BIN_DIR=$(CDPATH= cd -- "$(dirname -- "$BIN")" && pwd)
BIN="$BIN_DIR/$(basename -- "$BIN")"

# 2) Copier le binaire dans l'espace de l'utilisateur (nom sans espaces pour Exec).
mkdir -p "$APP_DIR"
cp -f "$BIN" "$APP_DIR/$APP_ID.x86_64"
chmod 0755 "$APP_DIR/$APP_ID.x86_64"
EXEC_PATH="$APP_DIR/$APP_ID.x86_64"

# 3) Installer les icônes dans le thème hicolor (toutes les tailles fournies).
for png in "$SCRIPT_DIR"/icon/${APP_ID}_*.png; do
	[ -f "$png" ] || continue
	sz=$(basename "$png" | sed -e "s/^${APP_ID}_//" -e 's/\.png$//')
	dst="$ICON_BASE/${sz}x${sz}/apps"
	mkdir -p "$dst"
	cp -f "$png" "$dst/$APP_ID.png"
done

# 4) Générer le lanceur .desktop. Icon = nom d'icône de thème (résolu par hicolor, donc
#    AUCUN chemin machine) ; Exec = chemin d'installation réel (entre guillemets : espaces OK).
mkdir -p "$DESKTOP_DIR"
cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=$APP_NAME
Comment=$COMMENT
Exec="$EXEC_PATH"
Icon=$APP_ID
Terminal=false
Categories=Game;ActionGame;
StartupNotify=true
EOF
chmod 0644 "$DESKTOP_FILE"

# 5) Rafraîchir les caches de bureau/icônes si les outils sont présents (sinon sans effet).
if command -v update-desktop-database >/dev/null 2>&1; then
	update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
	gtk-update-icon-cache -f -t "$ICON_BASE" >/dev/null 2>&1 || true
fi

echo "Installé : $APP_NAME"
echo "  binaire : $EXEC_PATH"
echo "  lanceur : $DESKTOP_FILE"
echo "Il apparaît dans le menu des applications (catégorie Jeux) et peut être épinglé à la barre des tâches."
echo "Pour désinstaller : ./uninstall.sh"
