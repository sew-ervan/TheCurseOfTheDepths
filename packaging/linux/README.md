# Lanceur Linux — The Curse of the Depths

Installe le jeu pour l'utilisateur courant (norme XDG), avec une vraie icône de lanceur et une
entrée dans le menu des applications. **Aucun droit root**, **aucun chemin codé en dur**.

## Contenu
- `install.sh` — installe le binaire, les icônes (thème hicolor) et le lanceur `.desktop`.
- `uninstall.sh` — retire proprement tout ce que l'installeur a posé (les sauvegardes du jeu sont conservées).
- `the-curse-of-the-depths.desktop` — entrée de bureau de référence (l'installeur en génère une avec le bon `Exec`).
- `icon/` — l'icône officielle (image d'ombre, identité partagée avec l'icône du `.exe`) en 16→512 px.

## Installation
Depuis ce dossier, le binaire Linux (`The Curse of the Depths.x86_64`, produit par l'export Godot
dans `dist/linux/`) étant disponible :

```sh
./install.sh                                   # détection automatique du binaire
./install.sh "/chemin/The Curse of the Depths.x86_64"   # ou chemin explicite
```

L'installeur :
1. copie le binaire dans `~/.local/share/the-curse-of-the-depths/` ;
2. installe les icônes dans `~/.local/share/icons/hicolor/<taille>/apps/` ;
3. génère `~/.local/share/applications/the-curse-of-the-depths.desktop` (avec le chemin d'exécution réel) ;
4. rafraîchit les caches de bureau/icônes si les outils sont présents.

Le jeu apparaît alors dans le menu des applications (catégorie **Jeux**) et peut être épinglé à la
barre des tâches. `Icon=the-curse-of-the-depths` est un **nom de thème** résolu par hicolor : aucun
chemin absolu propre à une machine n'est écrit dans le `.desktop`.

## Désinstallation
```sh
./uninstall.sh
```

## Notes
- `$XDG_DATA_HOME` est respecté s'il est défini (sinon `~/.local/share`).
- L'icône de **fenêtre / barre des tâches au runtime** est gérée séparément par le jeu lui-même
  (`project.godot config/icon`) et n'est pas affectée par ce lanceur.
