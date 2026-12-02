# État de préparation commerciale — The Curse of the Depths

> Synthèse décisionnelle (2026-12). Détail complet : `ASSET_PROVENANCE.md` et
> `THIRD_PARTY_LICENSES.md`. **Ce document ne vaut pas avis juridique.**

## Verdict
**Tous les bloquants « assets à provenance IA non prouvée » sont LEVÉS** (portraits boss 3-6, portraits
de dialogue boss 0/1, 6 portraits de classe, matériaux de biome — tous remplacés par des créations
ORIGINALES internes). Il **reste, avant mise en vente**, des **vérifications documentaires** à la charge
du propriétaire (licences écrites des sprites de COMBAT tiers Elthen/Calciumtrice, icônes manette,
musiques mintodog, packs LuizMelo) et la création des comptes/pages Steam-itch.io. **Ce n'est donc pas
encore « prêt à vendre » tant que ces confirmations ne sont pas réunies** — mais plus aucun remplacement
graphique n'est requis de ma part.

## ✅ Bloquant LEVÉ (2026-12) — matériaux de biome
- **Matériaux de biome** (`environments/biomes/*/{floor,wall}{,_n}.png`) : **REMPLACÉS par des
  créations ORIGINALES** générées par `tools/gen_biome_mats.gd` (procédural : bruit de valeur
  multi-octaves tileable + Voronoi/dalles + normal maps, accents par biome). 256×256 seamless.
  → **ORIGINAL INTERNE**. Plus aucun asset tiers pour les biomes.

## ✅ Bloquant LEVÉ (2026-12) — portraits de boss 3-6
- **Boss_3..6** (Reine, Golem, Aetherax, Créateur) : **REMPLACÉS par des portraits ORIGINAUX**
  procéduraux (`tools/gen_boss_portraits.gd` — silhouettes distinctes par metaballs + ombrage +
  liseré + VFX d'identité, fond transparent). Remplacés dans **les deux** usages : sprites in-game
  (`textures/Boss_*`, anims re-cuites) ET portraits de dialogue (`bosses/boss_*`). L'**avatar par
  défaut** et la **silhouette abysse** (monde 6) sont re-dérivés du nouveau Boss_6. Anciens archivés
  hors build (`archive/old_boss_portraits/`). Hitbox re-calé sur la silhouette (tests FAILS 0).
  → **ORIGINAL INTERNE**.

## ✅ Bloquant LEVÉ (2026-12) — portraits de dialogue boss 0/1 + 6 portraits de classe
- **REMPLACÉS par des créations ORIGINALES** (`tools/gen_char_portraits.gd`, même cœur de rendu que
  les portraits de boss : metaballs + ombrage + liseré + VFX d'identité, fond transparent, 512²).
  - `bosses/boss_roi_gobelin.png` : roi gobelin (oreilles, couronne dorée, crocs, vert caverne).
  - `bosses/boss_roi_liche.png` : roi liche (crâne, orbites cyan, couronne d'os).
  - `characters/portraits/portrait_{knight,assassin,mage,berserker,ranger,paladin}.png` : 6 bustes à
    coiffe propre par classe (heaume+plumet / capuche / chapeau conique / cornes / capuche+plume /
    heaume+halo), palettes alignées sur les icônes de classe originales.
- Remplacés dans **tous** les usages : UI de sélection de classe (hub), dialogues de boss, profils.
  (Pas de sprite de combat concerné → pas de re-bake, pas de hitbox.) Anciens archivés hors build
  (`archive/old_portraits_boss01_classes_2026-12/`). Chargement + transparence vérifiés
  (`tools/test_portraits.gd` FAILS 0). → **ORIGINAL INTERNE**.

## ⚠️ Validé SOUS CONDITIONS (OK commercial si obligations respectées)
- **Boss_1/2 (Elthen)** : pas de crypto/NFT, pas d'entraînement d'IA, attribution « Elthen »
  conseillée, ne pas redistribuer les PNG bruts. → joindre le texte de licence de la page itch.io.
- **`player_knight/assassin/mage` (Calciumtrice, CC-BY 3.0)** : attribution obligatoire (auteur +
  titre + lien + licence). Déjà ajoutée aux crédits en jeu (`assets/CREDITS.txt`).
- **Sprites HD LuizMelo** : confirmer la licence pack par pack + joindre les fichiers License.

## ❓ À confirmer (vérification simple)
- `player_berserker/ranger/paladin` (dérivés Calciumtrice probables).
- Pistes musicales **mintodog** (CC0 ou CC-BY selon la page OpenGameArt).
- Icônes manette (probable CC0 Xelu/Kenney).
- Anciens SFX (attack/hit/collect/…).

## ✅ En ordre
- Musiques `amb_*` (musicgen) + majorité des SFX (sfxgen) : **originaux internes** (CC0).
- Police : Arial retiré ; police par défaut Godot (OFL).
- Moteur : Godot MIT (écran « Licences » en jeu présent).
- Packaging : `packaging/make_packages.sh` (exe + CREDITS + THIRD_PARTY_LICENSES.txt propres).

## Actions restantes (ordre conseillé) — toutes côté propriétaire
1. Joindre les **licences écrites** des sprites de COMBAT tiers : Elthen (`Boss_1_*`/`Boss_2_*`) et
   Calciumtrice (`player_*`) — capture de la page / fichier License.
2. Confirmer : packs LuizMelo (pack par pack), pistes mintodog (piste par piste), icônes manette
   (Xelu/Kenney CC0).
3. Comptes & pages Steam (Steamworks, Steam Direct) / itch.io.
→ Plus aucun **remplacement graphique** requis : tous les assets à provenance IA non prouvée ont été
remplacés par des créations originales internes.
