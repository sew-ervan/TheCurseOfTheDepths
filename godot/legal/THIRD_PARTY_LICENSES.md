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

## Inventaire des assets graphiques

> 🔎 **Enquête de provenance détaillée (empreintes sha1 vs `legacy/`, crédits legacy, recherche web)
> dans [`ASSET_PROVENANCE.md`](ASSET_PROVENANCE.md)** ; verdict commercial synthétique dans
> [`COMMERCIAL_READINESS.md`](COMMERCIAL_READINESS.md). Résumé ci-dessous.

| Dossier / fichier | Origine identifiée | Licence | Statut |
|---|---|---|---|
| `characters/{soldier,orc*,wizard,huntress,martial_hero,fantasy_warrior,hero_knight,goblin,skeleton,flying_eye,mushroom,necromancer,sorcerer}` | **LuizMelo** (itch.io) | free incl. commercial + attribution (confirmer pack par pack) | ⚠️ sous conditions |
| `textures/Boss_1_*`, `Boss_2_*` (planches 8×4) | **Elthen** (Goblin King / Lich) | CC BY-NC 4.0 + perm. commerciale (hors crypto/IA) | ⚠️ sous conditions |
| `textures/Boss_3..6_*.png` + `bosses/boss_{reine,golem,aetherax,createur}.png` | **ORIGINAL** (remplacés — `tools/gen_boss_portraits.gd`) | œuvre du projet | ✅ original interne |
| `bosses/boss_{roi_gobelin,roi_liche}.png` ; `characters/portraits/portrait_*.png` | **ORIGINAL** (remplacés — `tools/gen_char_portraits.gd`) | œuvre du projet | ✅ original interne |
| `textures/player_{knight,assassin,mage}.png` | **Calciumtrice** (OpenGameArt, modifiés) | **CC-BY 3.0** (attribution) | ⚠️ sous conditions |
| `textures/player_{berserker,ranger,paladin}.png` | dérivés probables Calciumtrice | CC-BY 3.0 si confirmé | ❓ à confirmer |
| `environments/biomes/*/{floor,wall}{,_n}.png` | **ORIGINAL** (remplacés — `tools/gen_biome_mats.gd`) | œuvre du projet | ✅ original interne |
| `ui/gamepad/**` (51 PNG + Nintendo) | probable **Xelu/Kenney** (CC0) | à confirmer | ❓ |
| `ui/avatar_default.png` ; `textures/boss_anim/*` | **dérivés** de Boss_6 / portraits Boss_* | hérite du statut Boss_3..6 | ❌ (hérite) |

**Bloquants résolus** : les portraits `Boss_3..6`, les portraits de dialogue des boss 0/1 et les 6
portraits de classe — tous jadis « IA locale » non documentée — ont été **remplacés par des créations
originales du projet** (`tools/gen_boss_portraits.gd`, `tools/gen_char_portraits.gd`), de même que les
matériaux de biome (`tools/gen_biome_mats.gd`). Il ne reste, côté graphismes, que des validations
**sous conditions d'attribution** (Elthen, Calciumtrice, LuizMelo — attributions dans
`assets/CREDITS.txt`) et des confirmations de source (icônes manette). Voir `COMMERCIAL_READINESS.md`.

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
- [x] **Portraits IA remplacés par de l'ORIGINAL** : `Boss_3..6`, dialogues boss 0/1
      (`boss_roi_{gobelin,liche}`) et 6 portraits de classe (`portrait_*`) → créations internes
      (`tools/gen_boss_portraits.gd`, `tools/gen_char_portraits.gd`). Matériaux de biome aussi.
- [ ] **CRITIQUE restant** : confirmer la licence commerciale des **sprites de COMBAT** tiers —
      `textures/Boss_1_*`/`Boss_2_*` (Elthen) et `player_*.png` (Calciumtrice) — par capture écrite.
- [ ] Licences LuizMelo confirmées **pack par pack** pour usage commercial (capture + fichier License).
- [ ] Icônes manette (`ui/gamepad`) : confirmer la source CC0 (Xelu/Kenney).
- [ ] Licence exacte de **chaque** piste musicale mintodog confirmée + attribution CC-BY si requise.
- [ ] `THIRD_PARTY_LICENSES.txt` inclus **à côté de l'exécutable** dans les packages itch/Steam.
