# Licences & attributions tierces — The Curse of the Depths

> ⚠️ **À FAIRE VÉRIFIER — ce document est un brouillon de travail, pas un avis juridique.**
> Avant toute mise en vente (Steam, itch.io…), **chaque** ressource tierce ci-dessous doit être
> vérifiée : sa licence doit **autoriser l'usage commercial ET la redistribution dans un jeu vendu**.
> Certaines licences (CC-BY, CC-BY-SA, GPL…) imposent des obligations (attribution visible,
> partage à l'identique, mise à disposition du code…). En cas de doute sur une ressource, la
> remplacer par une équivalente en **CC0 / domaine public** ou par un asset acheté avec licence
> commerciale claire. Conserve une **preuve écrite** (capture de la page de licence, e-mail de
> l'auteur, facture) pour chaque ressource.

Le jeu affiche déjà des crédits en jeu (`assets/CREDITS.txt`, écran Crédits). Ce fichier en est la
version détaillée destinée à la conformité.

---

## Moteur

| Composant | Auteur | Licence | Obligation |
|---|---|---|---|
| **Godot Engine 4.7** | Godot Foundation & contributeurs | **MIT** | Inclure la mention de licence MIT de Godot (voir ci-dessous). Usage commercial : ✅ autorisé, aucune redevance. |

La licence MIT de Godot impose d'inclure la notice de copyright. Godot expose sa liste de licences
via `Engine.get_license_text()` / `Engine.get_copyright_info()` — **à afficher dans un écran
« Licences »** (voir la section « À implémenter » plus bas). C'est une obligation, pas une option.

## Musique d'ambiance par monde — composition ORIGINALE (projet)

Les ambiances de biome `assets/audio/music/amb_*.ogg` (cavern, ice, hell, **stone, ether, divine,
abyss**) sont des **compositions originales générées algorithmiquement** par l'outil du projet
`godot/tools/musicgen/` (synthèse additive, progressions d'accords diatoniques propres à chaque
biome, écho + passe-bas). **Aucune ressource tierce**, aucun échantillon externe : œuvre du projet.

- Licence : **propriété du projet** (assimilable CC0 — aucune obligation d'attribution tierce).
- Reproductible : `go run ./tools/musicgen <dossier>` → WAV, puis `ffmpeg -c:a libvorbis` → OGG.
- Mapping monde → piste : `GameData.BIOME_MUSIC` (mondes 0..6, chacun une piste distincte).

## Musique — mintodog (OpenGameArt.org)

Source : https://opengameart.org/users/mintodog
Pistes utilisées (menu/hub, exploration, boss, victoire, défaite) : voir `assets/CREDITS.txt`.

- **À VÉRIFIER piste par piste** : sur OpenGameArt, la licence est indiquée **sur chaque page**
  (souvent **CC0**, parfois **CC-BY 3.0/4.0**). 
  - **CC0** → aucune obligation (attribution recommandée par courtoisie).
  - **CC-BY** → **attribution obligatoire** (nom de l'auteur + titre + licence + lien), y compris
    dans un jeu commercial. La mention actuelle dans les crédits couvre cela **si** le libellé exact
    exigé par la page est respecté.
- Action : lister ci-dessous chaque fichier `.ogg` → titre exact → URL de la page → licence exacte.

| Fichier | Titre | Page | Licence |
|---|---|---|---|
| `music_1.ogg` … | *(à compléter)* | *(URL)* | *(CC0 / CC-BY …)* |
| `boss_w*.ogg` … | *(à compléter)* | *(URL)* | *(…)* |

## Graphismes personnages — LuizMelo « Tiny RPG Character Asset Pack » (Soldier & Orc)

Source : itch.io (LuizMelo). Sprites adaptés (recadrage, format, différenciation des classes).

- **À VÉRIFIER** : lire le fichier de licence du pack (page itch.io / fichier `License.txt` fourni).
  Beaucoup de packs LuizMelo sont **« free to use, including commercial »** avec **attribution**,
  et **interdisent la revente des assets bruts** — ce qui est compatible avec un jeu vendu, mais
  **confirme-le noir sur blanc** et garde une capture.
- Si la licence interdit l'usage commercial → **remplacer** ces sprites avant la vente.

## Sons d'effet (SFX)

- Recenser l'origine de chaque SFX (`hit`, `attack`, `collect`, `gameover`, `victory`…). Si générés
  par toi ou pris en CC0 → OK. Sinon, appliquer la même vérification que ci-dessus.

## Polices

- Si une police non-système est embarquée, vérifier sa licence (beaucoup sont SIL OFL = OK
  commercial avec la notice). Si seule la police par défaut de Godot est utilisée → rien à faire.

---

## À implémenter dans le jeu (obligation de conformité)

1. **Écran « Licences tierces »** accessible depuis les Crédits, affichant :
   - la licence MIT de Godot (`Engine.get_license_text()`),
   - les attributions CC-BY exactes (auteur/titre/lien/licence) pour chaque asset concerné.
2. **Fichier `THIRD_PARTY_LICENSES.txt`** livré **à côté de l'exécutable** dans le build
   (recommandé par la plupart des licences et par Valve).

## Statut

- [x] Crédits en jeu présents (`assets/CREDITS.txt`).
- [ ] Licence exacte de **chaque** piste musicale confirmée + attribution CC-BY au format requis.
- [ ] Licence du pack de personnages confirmée pour usage **commercial**.
- [ ] Origine/licence de **chaque** SFX confirmée.
- [ ] Écran « Licences » (Godot MIT + CC-BY) implémenté.
- [ ] `THIRD_PARTY_LICENSES.txt` inclus dans le build.
