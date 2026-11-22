# The Curse of the Depths — Inventaire des ressources (bible de production)

> Document de pré-production. Statuts : ✅ fait · 🟡 partiel · 🎨 art original créé ici
> (icônes vectorielles / matériaux tuilables) · ⛔ nécessite un dessinateur ou un
> générateur d'images/audio (impossible dans cet environnement — voir « Mur de capacité »).

## Mur de capacité (vérifié, Partie 1)
Cet environnement n'a **aucun générateur d'images ni d'audio** et aucun n'est
connectable/installable qui produise des **spritesheets de personnage cohérentes
image-par-image** ou de la **musique originale**. Outils réels disponibles :
Python/Pillow/numpy, ImageMagick, ffmpeg (traitement), Godot 4.7 (moteur).
Art réellement productible ici : **icônes/illustrations vectorielles (SVG→PNG)** et
**matériaux de surface tuilables (génération procédurale de matériau + normal maps)**.
Tout dessin de personnage/monstre/boss et toute composition audio = ⛔.

---

## 1. Classes jouables (6)
| Classe | Enum | Sprite gameplay actuel | Icône UI | Anim. dessinées requises | Statut |
|---|---|---|---|---|---|
| Guerrier | KNIGHT | `player_knight.png` (strip) | `ui/classes/knight.png` 🎨 | idle/walk/attack/hurt/death distinctes | sprite ⛔ · icône ✅ · héros animé via Soldier 🟡 |
| Assassin | ASSASSIN | `player_assassin.png` | `ui/classes/assassin.png` 🎨 | idem + esquive | sprite ⛔ · icône ✅ |
| Mage | MAGE | `player_mage.png` | `ui/classes/mage.png` 🎨 | idem (caster, distance) | sprite ⛔ · icône ✅ |
| Berserker | BERSERKER | `player_berserker.png` | `ui/classes/berserker.png` 🎨 | idem | sprite ⛔ · icône ✅ |
| Rôdeur | RANGER | `player_ranger.png` | `ui/classes/ranger.png` 🎨 | idem (arc) | sprite ⛔ · icône ✅ |
| Paladin | PALADIN | `player_paladin.png` | `ui/classes/paladin.png` 🎨 | idem | sprite ⛔ · icône ✅ |

Écran de sélection (hub) : icônes intégrées au-dessus des statues avec état de survol
(agrandissement + flottement + éclaircissement). ✅ Illustrations de présentation par classe ⛔.

## 2. Monstres (8) + Boss (6)
| Ennemi | Enum | Sprite actuel | Anim HD présente | Design distinct requis | Statut |
|---|---|---|---|---|---|
| Marcheur | WALKER | `walker.png` | Orc vert (idle/walk/hurt) ✅ | silhouette propre | 🟡 (anim via Orc) |
| Poursuivant | CHASER | `chaser.png` | Orc rouge ✅ | — | 🟡 |
| Kamikaze | KAMIKAZE | `chaser.png` | Orc bleu ✅ | silhouette volatile | 🟡 |
| Tireur | SHOOTER | `shooter.png` | — | caster à distance dédié | ⛔ dessin |
| Slime | SLIME | `chaser.png` (×2.8) | — | blob dédié + saut | ⛔ dessin |
| Petit slime | SMALL_SLIME | `chaser.png` (×1.4) | — | variante blob | ⛔ dessin |
| Nécromancien | NECROMANCER | `necromancer/shooter.png` | — | caster sombre + invocation | ⛔ dessin |
| Sorcier | SORCERER | `sorcerer/shooter.png` | — | caster magique | ⛔ dessin |
| Boss 1–6 | — | `Boss_1..6.png` + portraits procéduraux | — | vraies spritesheets de boss multi-phases | ⛔ dessin |

## 3. Biomes & textures (7 biomes)
Biomes (indices `biome_grade`) : 0 cavernes · 1 glace · 2 enfer · 3 pierre/golem ·
4 éther · 5 créateur · 6 abysse. Sols/murs = tuiles procédurales + shader relief +
**normal maps réelles** (27 fichiers, `textures/normals/`). ✅ éclairage par pixel.
| Besoin | Statut |
|---|---|
| Matériaux tuilables par biome (sol/mur/roche) haute qualité + variantes | 🎨 productible ici (procédural de matériau) — non encore fait |
| Normal maps des sprites existants | ✅ (27 fichiers) |
| Décor dessiné (architecture, props) | ⛔ dessin |

## 4. Interface & icônes
| Élément | Statut |
|---|---|
| Icônes de classes (6) | 🎨 ✅ `ui/classes/*.svg+png` |
| Icônes de stats (PV/dégâts/armure/vitesse/crit) | 🎨 productible — à faire |
| Icônes d'objets / compétences / monstres | 🎨 productible — à faire |
| Illustrations de boss (UI) | ⛔ dessin |
| HUD lisible (séparé du post-traitement) | ✅ |

## 5. Audio
Musiques de zone/combat/boss (11 pistes) + SFX existants = ✅ branchés.
Jingles de salle = ✅. **Création** de nouvelles musiques/SFX = ⛔ (aucun générateur audio).

---

## Pour débloquer les ⛔ (ce qui manque précisément)
1. **Un pack d'assets dessiné** cohérent (classes + monstres + boss animés) sous licence
   commerciale → je l'intègre entièrement (découpe, SpriteFrames, câblage, normal maps).
2. **OU** connecter un **service de génération d'images** (via MCP/API autorisée) → je
   génère puis intègre selon des specs par ressource.
3. **Audio** : fournir des fichiers sous licence compatible (ou connecter un générateur
   audio) → je les câble par zone/événement.
Les specs précises (dimensions, nb de frames, pivots) sont prêtes dans ce document et
seront complétées par ressource dès la source d'art choisie.
