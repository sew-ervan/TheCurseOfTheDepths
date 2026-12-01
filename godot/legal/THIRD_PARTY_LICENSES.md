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

- La plupart des SFX (`sfx_melee_heavy`, `sfx_slash_light`, `sfx_arrow`, `sfx_magic`, `sfx_holy`,
  `sfx_rage`, `sfx_shadow`, `sfx_shield`, `sfx_impact_*`, `sfx_crit`, `sfx_hit_boss`, `sfx_kill`) sont
  **synthétisés hors ligne par l'outil maison `tools/sfxgen`** (Go, bibliothèque standard) → **œuvre
  originale du projet, assimilable CC0**, régénérables (`go run ./tools/sfxgen ../../assets/sounds`).
- SFX plus anciens (`attack`, `hit`, `collect`, `sfx_coin`, `sfx_shoot`, `sfx_dash`, `sfx_explosion`,
  `sfx_powerup`, `sfx_blip`, `sfx_boss_roar`, `room_clear`, `room_fail`) : **à confirmer** (générés
  type sfxr / libres de droits selon les crédits — vérifier qu'aucun n'est sous licence restrictive).

## Polices

- ✅ **RÉSOLU (2026-12)** : un fichier **`assets/fonts/arial.ttf`** (Arial = police **propriétaire**
  Microsoft/Monotype, **interdite à la redistribution** dans un produit commercial) traînait dans le
  projet. Il n'était **référencé nulle part** (aucun `default_font`, aucune mention dans les scènes/
  thèmes). **Supprimé** du dépôt pour écarter toute violation au packaging.
- Le jeu utilise désormais **uniquement la police par défaut de Godot** (Open Sans, **SIL OFL** —
  usage commercial OK, la notice OFL est couverte par `Engine.get_license_text()`). Rien à embarquer.

## Inventaire des assets graphiques — à confirmer avant vente

| Dossier / fichier | Nature | Origine probable | Licence | Statut |
|---|---|---|---|---|
| `assets/characters/{soldier,orc,orc_blue,orc_red}` | sprites ennemis/base | LuizMelo « Tiny RPG Character Pack » | free incl. commercial + attribution (**à confirmer**) | ⚠️ |
| `assets/characters/{wizard,huntress,martial_hero,fantasy_warrior,hero_knight}` | sprites classes | LuizMelo (packs Wizard/Huntress/Martial Hero/Fantasy Warrior/Hero Knight) | idem — **à confirmer pack par pack** | ⚠️ |
| `assets/characters/{goblin,skeleton,flying_eye,mushroom,necromancer,sorcerer}` | monstres | LuizMelo « Monsters Creatures Fantasy » | idem — **à confirmer** | ⚠️ |
| `assets/textures/Boss_1..6_*.png` | portraits de boss | **INCONNUE** (pack ? commande ? génération ?) | **NON IDENTIFIÉE** | ❌ **bloquant** |
| `assets/textures/player_*.png` | sprites de classe 32px | **INCONNUE** | **NON IDENTIFIÉE** | ❌ |
| `assets/environments/biomes/*/floor.png,wall.png` | matériaux de sol/mur | **INCONNUE** | **NON IDENTIFIÉE** | ❌ |
| `assets/ui/gamepad/**` (51 PNG + Nintendo) | prompts manette | probable **Xelu's Free Controller Prompts** ou **Kenney** (CC0) | **à confirmer** (si CC0 → OK) | ⚠️ |
| `assets/ui/avatar_default.png` | avatar/icône (ombre) | **dérivé de `Boss_6`** (recoloration par le projet) | dépend de la licence de Boss_6 | ❌ (hérite de Boss_6) |
| `assets/textures/boss_anim/*` | anims boss cuites | **dérivées** des portraits Boss_* + VFX du projet | dépend de la licence des portraits Boss_* | ❌ (hérite des portraits) |

**Priorité absolue** : identifier la provenance des **portraits de boss `Boss_1..6`**, des
**`player_*.png`** et des **matériaux de biome**. Tant que leur licence n'est pas prouvée compatible
usage commercial + redistribution, **le jeu ne peut pas être vendu légalement**. Si la provenance
reste introuvable → **les remplacer** par des assets CC0 (p. ex. OpenGameArt/Kenney/itch.io CC0) ou
des commandes avec cession de droits écrite. L'avatar par défaut et les anims boss en **héritent**.

---

## À implémenter dans le jeu (obligation de conformité)

1. **Écran « Licences tierces »** accessible depuis les Crédits, affichant :
   - la licence MIT de Godot (`Engine.get_license_text()`),
   - les attributions CC-BY exactes (auteur/titre/lien/licence) pour chaque asset concerné.
2. **Fichier `THIRD_PARTY_LICENSES.txt`** livré **à côté de l'exécutable** dans le build
   (recommandé par la plupart des licences et par Valve).

## Statut

- [x] Crédits en jeu présents (`assets/CREDITS.txt`).
- [x] Police propriétaire **Arial supprimée** (le jeu n'utilise que la police par défaut de Godot, OFL).
- [x] Musiques d'ambiance de biome (`amb_*`) = **composition originale** du projet (CC0).
- [x] Majorité des SFX = **génération originale** `sfxgen` (CC0).
- [x] Écran « Licences » en jeu présent (`Main._show_licenses` : `Engine.get_license_text()` + CREDITS).
- [ ] **CRITIQUE** : provenance/licence des **portraits de boss `Boss_1..6`**, **`player_*.png`** et
      **matériaux de biome** — NON IDENTIFIÉE → bloquant pour la vente (voir inventaire).
- [ ] Licences LuizMelo confirmées **pack par pack** pour usage commercial (capture + fichier License).
- [ ] Icônes manette (`ui/gamepad`) : confirmer la source CC0 (Xelu/Kenney).
- [ ] Licence exacte de **chaque** piste musicale mintodog confirmée + attribution CC-BY si requise.
- [ ] `THIRD_PARTY_LICENSES.txt` inclus **à côté de l'exécutable** dans les packages itch/Steam.
