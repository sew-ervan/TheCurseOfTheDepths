# The Curse of the Depths

Rogue-lite d'action en vue de dessus — **version Godot 4.7 / GDScript**, portage et évolution
d'un prototype C++/SFML d'origine.

> Créé par **Ervan34**.

---

## Structure du dépôt

- **`godot/`** — le jeu actuel (Godot 4.7, GDScript). C'est le projet principal.
  - `godot/tools/` — outils **hors-ligne en Go** (génération de données : profils d'IA,
    succès → JSON lus par le jeu au runtime) + scripts de test et de prévisualisation.
  - `godot/assets/`, `godot/scripts/`, `godot/autoload/`, `godot/scenes/` — contenu du jeu.
- **`legacy/`** — ancien prototype **C++ / SFML** (archivé, conservé pour référence historique).

## Build / exécution (Godot)

Ouvrir le dossier `godot/` avec **Godot 4.7**, ou exporter en ligne de commande avec le
préréglage *Windows Desktop* (voir `godot/export_presets.cfg`).

Les outils Go se régénèrent depuis `godot/tools/<outil>/` (`go run .`), produisant les JSON
de données embarqués dans l'export.

## Fonctionnalités

- Plusieurs mondes et boss à lore évolutif, boucle New Game+ à difficulté croissante
- Classes jouables, dash, génération de salles, boutique / forgeron / autels / défis
- Coopératif LAN, système de succès, run quotidienne
- Options complètes (vidéo, audio, accessibilité, remap clavier/souris/manette)
- Icônes et libellés **adaptatifs selon la manette** (Xbox / PlayStation / Nintendo)

## Licences des ressources

Les packs d'assets tiers utilisés sont sous licences compatibles avec une distribution
commerciale (p. ex. CC0). Voir les crédits en jeu et les fichiers de licence associés.

Avec l'aide de l'Intelligence Artificielle pour des textures
