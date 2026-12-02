# Provenance des assets — enquête (The Curse of the Depths)

> Document d'ENQUÊTE (2026-12). But : tracer l'origine réelle et la licence de chaque ressource,
> avec les preuves trouvées et ce qui manque. **Pas un avis juridique.** Les conclusions marquées
> « À CONFIRMER » ou « NON IDENTIFIÉE » **bloquent** la commercialisation tant qu'elles ne sont pas
> prouvées. Méthode : métadonnées PNG (aucune — chunks texte retirés), **historique git**,
> **comparaison d'empreintes sha1 avec l'ancienne version C++ (`legacy/`)**, **crédits legacy**,
> **recherche web** (itch.io / OpenGameArt). Statuts : VALIDÉ COMMERCIAL / VALIDÉ SOUS CONDITIONS /
> À CONFIRMER / NON COMPATIBLE / ORIGINAL INTERNE.

## Méthode & preuves disponibles
- Les PNG n'ont **aucune métadonnée** d'auteur (chunks `tEXt` retirés).
- Tous les assets ont été ajoutés en un commit « Checkpoint » (`85311bc`) sans doc de source.
- **`legacy/assets/CREDITS.txt`** (ancienne version C++/SFML) documente des sources — mais la
  « refonte graphique » Godot a **remplacé une partie** des assets, donc ces crédits sont à
  **recouper fichier par fichier** (empreintes). Plusieurs se sont révélés **périmés/incorrects**.

---

## 1. Portraits de boss

### Boss_1 « Roi Gobelin » / Boss_2 « Roi Liche » — planches animées 8×4
- **Preuve** : `sha1(godot/.../Boss_1) == sha1(legacy/.../Boss_1)` (idem Boss_2) → présents dès la
  version C++, **non** documentés dans les crédits legacy (qui ne mentionnaient que des « dragons »).
- **Recherche web** : correspondent aux packs **Elthen** (« 2D Pixel Art Goblin King Sprites » et
  « 2D Pixel Art Lich Sprites », elthen.itch.io) — même sujet (roi gobelin sur trône / liche sur
  trône de glace), même structure d'animation (idle/mouvement/attaque en planche).
- **Licence Elthen** : base **CC BY-NC 4.0** + **permission supplémentaire d'usage COMMERCIAL**
  (sauf projets **crypto/NFT/blockchain** et sauf **entraînement d'IA générative**) ; interdiction
  de revendre les assets bruts ; attribution appréciée (pas toujours strictement requise, varie par
  pack). Sources : elthen.itch.io (pages des packs), patreon.com/elthen.
- **Statut : VALIDÉ SOUS CONDITIONS** — usage commercial OK **si** : ✅ pas de crypto/NFT,
  ✅ pas d'entraînement d'IA, ✅ attribution « Elthen » conseillée, ✅ ne pas redistribuer les PNG
  bruts hors du jeu. **À finaliser par le user** : confirmer visuellement le pack exact + télécharger
  le texte de licence depuis la page itch.io et le joindre au dépôt.

### Boss_3 « Reine Démoniaque », Boss_4 « Roi Golem », Boss_5 « Aetherax », Boss_6 « Le Créateur »
- **Origine ancienne** : portraits détaillés 1500×1500, crédit legacy (« dragons OpenGameArt »)
  **démontré FAUX** (sha1 ≠ pack), source réelle inconnue — **confirmé par le propriétaire comme
  probablement généré par IA (Gemini / Nano Banana)**, sans documentation des conditions → non
  exploitable commercialement.
- **RÉSOLU (2026-12)** : **REMPLACÉS par des portraits ORIGINAUX** générés par
  `tools/gen_boss_portraits.gd` (procédural : silhouettes **distinctes** par metaballs — démon
  cornu-ailé / golem de pierre à gemme / entité éthérée à orbe / être doré à halo — + ombrage
  directionnel + grain + liseré + VFX d'identité, fond transparent). 512². Remplacés dans
  `textures/Boss_*` (sprites) ET `bosses/boss_*` (dialogues) ; anims boss re-cuites ; avatar + abyss
  re-dérivés. Anciens archivés hors build (`archive/old_boss_portraits/` + sous-dossier `dialogue/`).
- **Statut : ORIGINAL INTERNE.** Outil conservé (régénérable). Création IA ? **Non** (100 % code).
  (Licence à fixer par le propriétaire — ne PAS présumer CC0.)

### ✅ Portraits « IA locale » boss 0/1 + classes — RÉSOLU (2026-12), REMPLACÉS par de l'ORIGINAL
- **Origine ancienne** : « illustration IA locale » non documentée (confirmée IA par le propriétaire),
  sans conditions d'usage exploitables → non exploitable commercialement.
- **RÉSOLU (2026-12)** : **REMPLACÉS par des portraits ORIGINAUX** générés par
  `tools/gen_char_portraits.gd` (même cœur de rendu que `gen_boss_portraits.gd` : silhouette par
  metaballs distincte + ombrage directionnel + liseré + VFX d'identité, fond transparent). 512².
  - `bosses/boss_roi_gobelin.png` : roi gobelin trapu — **oreilles pointues + couronne dentelée dorée
    + crocs + yeux jaunes**, vert caverne. (Distinct des sprites de COMBAT Elthen, conservés.)
  - `bosses/boss_roi_liche.png` : souverain mort-vivant — **crâne à orbites cyan + mâchoire + couronne
    d'os/fer**, palette froide. 
  - `characters/portraits/portrait_*.png` (6) : bustes à **coiffe propre par classe** — chevalier
    (heaume + visière + plumet), assassin (capuche + yeux rouges), mage (chapeau conique étoilé),
    berserker (cornes + peinture de guerre), rôdeur (capuche + plume), paladin (heaume à crête +
    halo). Palettes reprises des icônes de classe originales (`assets/ui/classes/*.svg`).
  - Anciens archivés hors build (`archive/old_portraits_boss01_classes_2026-12/`).
- **Statut : ORIGINAL INTERNE.** Outil conservé (régénérable). Création IA ? **Non** (100 % code).
  (Licence à fixer par le propriétaire — ne PAS présumer CC0.)

## 2. Sprites de classe `player_*.png` (128×32 = 4 frames 32×32)
- **player_knight / player_assassin / player_mage** : présents dans legacy ; crédit legacy =
  **Calciumtrice**, « Animated Warrior / Rogue / Wizard » (OpenGameArt), **CC-BY 3.0**. Les versions
  Godot ont un **sha1 différent** du legacy → **modifiées** (recolor/édition) — permis par CC-BY.
  → **VALIDÉ SOUS CONDITIONS** : usage commercial OK avec **attribution « Calciumtrice » + lien +
  licence CC-BY 3.0** (œuvres modifiées). Sources OpenGameArt dans `legacy/assets/CREDITS.txt`.
- **player_berserker / player_ranger / player_paladin** : **nouveaux** en Godot (absents du legacy),
  mêmes dimensions 128×32 → très probablement **recolors/dérivés des sprites Calciumtrice** pour les
  3 classes ajoutées. → **À CONFIRMER** (si dérivés Calciumtrice → même statut CC-BY 3.0 ; sinon
  préciser la source). À vérifier visuellement par le user.

## 3. Matériaux de biome (`environments/biomes/*/{floor,wall}{,_n}.png`)
- Les anciens (128×128, source inconnue) ont été **REMPLACÉS (2026-12) par des créations ORIGINALES**
  générées par `tools/gen_biome_mats.gd` : procédural 100 % (bruit de valeur multi-octaves **tileable**
  + **Voronoi** pour les dalles + **normal maps** dérivées du relief), 256×256 seamless, palette et
  accents propres à chaque biome (braises enfer, éclats abysse/créateur, cristaux glace, mousse pierre).
- **Statut : ORIGINAL INTERNE.** Outil de génération conservé (régénérable à l'identique). Preuve :
  `tools/gen_biome_mats.gd` dans le dépôt. (Licence à fixer par le propriétaire — ne PAS présumer CC0.)

## 4. Autres sprites (ennemis / monstres / classes HD)
- `assets/characters/{soldier,orc*,wizard,huntress,martial_hero,fantasy_warrior,hero_knight,goblin,
  skeleton,flying_eye,mushroom,necromancer,sorcerer}` : packs **LuizMelo** (itch.io). → **VALIDÉ SOUS
  CONDITIONS** (licences LuizMelo généralement « free incl. commercial » + attribution, revente des
  bruts interdite) — **confirmer pack par pack** et joindre les fichiers License. (Ces sprites DESSINÉS
  sont les visuels réellement affichés en jeu ; les `player_*.png` 32px servent de carrier logique.)

## 5. Audio
- **ORIGINAL INTERNE** : musiques `assets/audio/music/amb_*.ogg` (outil `tools/musicgen`), majorité
  des SFX (`tools/sfxgen`). Preuve : outils Go du dépôt, régénérables à l'identique. → assimilable CC0.
- **mintodog** (OpenGameArt) : pistes menu/exploration/boss/victoire/défaite. → **À CONFIRMER piste
  par piste** (CC0 ou CC-BY selon la page). Attribution dans `assets/CREDITS.txt`.
- SFX plus anciens (attack/hit/collect/…) : **À CONFIRMER** (génération type sfxr / libres selon les
  crédits).

## 6. Police & moteur
- **Police** : **Arial RETIRÉE** (propriétaire, non utilisée). Le jeu n'utilise que la police par
  défaut de Godot (**Open Sans, SIL OFL** — commercial OK). → VALIDÉ.
- **Godot Engine 4.7** : **MIT** (+ licences des bibliothèques via `Engine.get_license_text()`,
  affichées dans l'écran « Licences » en jeu). → VALIDÉ COMMERCIAL.

## 7. Icônes manette (`assets/ui/gamepad/**`, 51 PNG + Nintendo)
- Non documentées. Style/structure proches de **Xelu's Free Controller Prompts** (CC0) ou **Kenney**
  (CC0). → **À CONFIRMER** (si CC0 confirmé → VALIDÉ COMMERCIAL). À vérifier par le user.

---

## Récapitulatif (classification)

| Catégorie | Examinés | Validé comm. | Sous conditions | À confirmer | Non comp. | Original |
|---|---:|---:|---:|---:|---:|---:|
| Sprites COMBAT boss (planches 1/2, Elthen) | 2 | 0 | 2 (Elthen) | 0 | 0 | 0 |
| Portraits boss (3-6) — remplacés | 4 | 0 | 0 | 0 | 0 | **4 ✅** |
| Portraits DIALOGUE boss 0/1 — remplacés | 2 | 0 | 0 | 0 | 0 | **2 ✅** |
| Portraits de CLASSE (6) — remplacés | 6 | 0 | 0 | 0 | 0 | **6 ✅** |
| `player_*` (knight/assassin/mage) | 3 | 0 | 3 (Calciumtrice) | 0 | 0 | 0 |
| `player_*` (3 nouvelles classes) | 3 | 0 | 0 | 3 | 0 | 0 |
| Matériaux de biome — remplacés | ~14 | 0 | 0 | 0 | 0 | **~14 ✅** |
| Sprites HD (LuizMelo) | ~16 packs | 0 | ~16 | 0 | 0 | 0 |
| Musique (amb_*) | 7 | 0 | 0 | 0 | 0 | 7 |
| Musique (mintodog) | ~11 | 0 | 0 | ~11 | 0 | 0 |
| SFX (sfxgen) | ~13 | 0 | 0 | 0 | 0 | 13 |
| Icônes manette | 51 | 0 | 0 | 51 | 0 | 0 |
| Police / Moteur | 2 | 2 | 0 | 0 | 0 | 0 |

## BLOQUANTS commerciaux — état

**Levés par remplacement ORIGINAL (2026-12)** :
1. ~~Portraits de boss `Boss_3..6`~~ → `tools/gen_boss_portraits.gd` (+ avatar défaut & anims boss
   re-dérivés).
2. ~~Matériaux de biome~~ → `tools/gen_biome_mats.gd`.
3. ~~Portraits de dialogue boss 0/1 + 6 portraits de classe (« IA locale »)~~ →
   `tools/gen_char_portraits.gd`.

**Restant à CONFIRMER par le propriétaire** (vérification de licence, pas de blocage création) :
- Sprites de **COMBAT** tiers : `textures/Boss_1_*`/`Boss_2_*` (**Elthen**, usage commercial permis
  hors crypto/IA — garder capture écrite) et `player_*.png` (**Calciumtrice**, CC-BY 3.0 — attribution).
- Icônes manette (Xelu/Kenney, probable CC0), pistes mintodog (licence par piste), packs LuizMelo.

Ces points relèvent d'une **vérification documentaire** (capture de page/licence), pas d'un remplacement.
Le reste est original interne ou validé sous conditions d'attribution.
