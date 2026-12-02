# État de préparation commerciale — The Curse of the Depths

> Synthèse décisionnelle (2026-12). Détail complet : `ASSET_PROVENANCE.md` et
> `THIRD_PARTY_LICENSES.md`. **Ce document ne vaut pas avis juridique.**

## Verdict
**NON prêt à la vente** tant que les 2 bloquants ci-dessous ne sont pas levés. Le reste est
largement en ordre (validé sous conditions d'attribution, ou original interne).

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

## ❌ Bloquants restants (découverts pendant l'intégration)
1. **Portraits de DIALOGUE des boss 0/1** (`bosses/boss_roi_gobelin.png`, `boss_roi_liche.png`) :
   illustrations « IA locale » non documentées (distinctes des sprites Elthen). → **À remplacer**
   (je peux générer des portraits assortis sur demande) ou prouver l'origine.
2. **Portraits de CLASSE** (`characters/portraits/portrait_*.png`, 6) : illustrations « IA locale »
   non documentées, affichées dans l'UI de sélection. → **À remplacer / prouver**.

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

## Actions restantes (ordre conseillé)
1. **user** : origine de `Boss_3..6` et des matériaux de biome (bloquants).
2. Joindre les fichiers de licence (Elthen, LuizMelo) + confirmer mintodog piste par piste.
3. Si origine d'un bloquant non prouvée → remplacement (je peux générer des matériaux de biome
   procéduraux CC0 et/ou intégrer des portraits de boss CC0, sur ta demande).
