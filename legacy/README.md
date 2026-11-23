# The Curse of the Depths

Un **rogue-lite d'action en vue de dessus**, développé en **C++ / SFML**.
Explorez 6 mondes, affrontez 6 boss, et recommencez en boucle (New Game+) de plus en plus difficile.

> Créé par **Ervan34**.

---

## ✨ Fonctionnalités

- 6 mondes / 6 boss avec lore évolutif et boucle New Game+ (difficulté croissante)
- 3 classes jouables (Chevalier, Assassin, Mage) avec dash et styles distincts
- Génération de salles, ennemis variés, boutique, forgeron, autels, défis
- Effets modernes : Bloom, éclairage d'ambiance, hit-stop, particules, fondu de transition
- Affichage adaptatif 16:9 (letterbox) compatible toutes résolutions
- Audio CC0 par contexte (mondes / boss)
- 100 % clavier-souris, options de réglages complètes (vidéo / audio / gameplay / touches)

## 🎮 Commandes (par défaut)

| Action | Touche |
|---|---|
| Déplacement | `Z` `Q` `S` `D` |
| Viser | Souris |
| Attaque (épée) | Clic gauche |
| Tir | Clic droit |
| Esquive (dash) | `Espace` |
| Interagir | `E` |
| Bombe | `F` |
| Inventaire | `Tab` |
| Pause | `Échap` |

## 🛠️ Compilation (Windows / MinGW)

Prérequis : **MSYS2 / MinGW-w64 (ucrt64)** avec **g++** et **SFML 2.6.x**.

```bash
# Build (script de secours fiable)
bash build.sh

# ou via make
make
```

> ⚠️ Le code utilise l'API **SFML 2.x** (pas 3.x).
> Après modification d'un fichier d'en-tête (`.h`), faire un build propre : `rm -rf obj && bash build.sh`.

L'exécutable produit est `TheCurseOfTheDepths.exe`.

## 📦 Distribution

```bash
bash package.sh   # assemble release/TheCurseOfTheDepths/ (exe + DLL + assets + README)
```

Le dossier `release/` est **portable** (aucune installation requise sur la machine du joueur).

## 📁 Structure

```
src/        Code source C++ (.cpp / .h)
assets/     Textures, sons, polices, shaders, icône, crédits
tools/      Petits utilitaires (découpe de sprites)
build.sh    Script de compilation
package.sh  Script de distribution
Makefile    Cible de build alternative
app.rc      Ressource Windows (icône + métadonnées)
```

## 📜 Crédits & licences

Code et contenu original : **© Ervan34**.

Le jeu utilise des ressources libres de la communauté **OpenGameArt** sous licences
**CC0** et **CC-BY 3.0** (musiques, certains sprites). Le détail complet des auteurs
et des licences se trouve dans [`assets/CREDITS.txt`](assets/CREDITS.txt).
