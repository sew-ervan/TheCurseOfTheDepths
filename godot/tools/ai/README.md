# Système d'IA — The Curse of the Depths

## Architecture (Go hors-ligne + GDScript à l'exécution)
- **Go** (`tools/ai/main.go`) : définit les **profils comportementaux** (catalogue d'attaques + règles
  par famille d'ennemi/boss), les **valide** via un **simulateur de combat** (Utility-AI + mémoire),
  produit un **rapport d'équilibrage** et exporte **`assets/data/ai_profiles.json`**.
- **GDScript** (`autoload/AIBrain.gd`) : moteur de décision à l'exécution. Charge les profils et choisit
  l'action avec **les mêmes règles** que le simulateur Go : score situationnel (portée/phase/recharge),
  **pénalité anti-répétition** (mémoire court-terme), roulette pondérée sur les meilleures options.
- Pas de pont natif Go↔Godot (pas de GDExtension fragile à l'export) : Go = outil/équilibrage, GDScript = jeu.

## Pourquoi ce n'est pas « de l'aléatoire »
La sélection combine : règles propres à l'ennemi (portée/phase), ajustement à la situation (distance au
joueur, phase de boss), mémoire des dernières actions (évite la répétition), et aléatoire **contrôlé**
(roulette sur le top 3). Un ennemi lointain privilégie le distant ; un boss en phase 3 débloque ses attaques
les plus fortes ; une attaque récente est pénalisée.

## Régénérer les profils + rapport
```
cd tools/ai
go run . ../../assets/data
```
Modifie le roster dans `main.go`, relance : le rapport signale les ennemis trop répétitifs
(répét% > 40), peu lisibles (télég% < 8) ou au catalogue sous-exploité.

## Intégration en jeu
- **Boss** (`Boss._run_patterns`) appelle `AIBrain.pick_action(profil, dist, phase, _ai_cd, _ai_mem)`
  puis `_execute_boss_action` mappe le **type** d'attaque (ranged/aoe/charge/dash/summon) vers les
  patterns existants (`_p_spread`/`_p_ring`/lunge/`_p_summon`). L'animation suit le type.
- **Ennemis normaux** (`Enemy._ai_try_attack` + `_execute_enemy_action`) : chaque type câblé
  (`ENEMY_PROFILE_NAMES`) choisit son attaque via le même moteur. Mapping :
  `ranged`→tir télégraphié visé, `aoe`→gerbe radiale télégraphiée (`_fire_ring`),
  `summon`→`_summon_minion`, `charge`/`dash`→ruée/téléport (`_begin_lunge`/`_begin_dash`),
  `melee`/`defend`→contact (l'IA ne fait que cadencer). Gardé par `engage_dist`.
  - Câblés : WALKER=goblin, CHASER=skeleton, SHOOTER=shooter, NECROMANCER, SORCERER.
  - **Non** câblés volontairement : KAMIKAZE (rush explosif) et SLIME (sauts) gardent leur
    identité codée en dur — l'IA n'est donc **pas identique** pour tous les monstres.
- Repli systématique : si le profil est absent ou AIBrain indisponible, l'ancienne logique reste active.

## Test d'intégration runtime
`godot --headless --script res://tools/test_ai.gd` : exerce `pick_action` sur chaque profil
(variété d'actions, respect de la portée/phase/recharge, exclusion offensive hors de portée).

## À étendre
- Strips d'attaque dédiés pour les monstres (le pack LuizMelo en fournit) → anim de cast propre.
- Câbler des casters NECROMANCER/SORCERER avec un visuel dessiné (packs Evil Wizard CC0).
