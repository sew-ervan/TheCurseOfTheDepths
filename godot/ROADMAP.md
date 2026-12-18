# The Curse of the Depths — Roadmap (Godot)

Récap de ce qui est **fait**, ce qui **reste**, et les **idées bonus**. (MAJ 2026-12-11 : combat, bouclier, formes de boss, NG+, inventaire, navigation des menus)

## 📊 État réel (audit 2026-12-10, vérifié dans le code)
Légende : ✅ terminé (implémenté + vérifié automatiquement) · 🟡 implémenté, **validation EN JEU
manquante** · 🔨 en cours · ⬜ à faire · ⛔ bloqué. « Vérifié » = tests headless/réseau exécutés,
JAMAIS « validé en jeu » tant que le user n'a pas joué (cf. `VALIDATION_CHECKLIST.md`).

| Sujet | État | Priorité | Prochaine action | Terminé quand |
|---|---|---|---|---|
| Jeu OG solo (contenu, boss, forge, hub, sauvegardes) | ✅ | — | — | — |
| P1 salle bloquée mondes 3+ | 🟡 | haute | jouer mondes 3-7 (nécromancien) | salle franchie sur plusieurs graines, solo + coop |
| P2 PV/mécaniques boss (refonte 2026-12-11, `BALANCE.md`) | 🟡 | très haute | duel des 7 boss en jeu | TTK ressenti OK, ouvertures lisibles |
| P3 plafonds de stats (+ reliques plafonnées hors tirage) | 🟡 | haute | run complète équipée | aucune stat cassée, courbe exigeante |
| P4 armes / P5 résistance monstres | 🟡 | moyenne | runs avec chaque arme | ni « one-shot », ni éponges |
| Diversité attaques boss/ennemis | ✅ | — | — | patterns + signatures + IA (fente/ruée/anneau/invocation) déjà en place |
| Cohérence de run (monde 1, coop sync, corruption) | 🟡 | haute | checklist « Cohérence de run » | 4 points cochés |
| Coop robustesse #8 (déconnexions) | ✅ | — | essai optionnel 2 PC | testé réseau réel (`test_coop_drop`) |
| #11 twist + écran de fin | 🟡 | moyenne | jouer un cycle NG+2 | ressenti validé |
| Builds Win/Linux | ✅ | — | — | rebuild `c4c4885` vérifié |
| **NEXT Mode 3D** | 🟡 jouable de bout en bout, finition en cours | haute | voir « Intervention majeure » | run NEXT complète jouée, solo et coop |
| **Android** | 🟡 APK debug produit | moyenne | installer et jouer sur téléphone | run jouée sur appareil réel |
| Steam (succès, classements) | ⛔ | — | compte Steamworks + App ID | — |
| Publication itch.io | ⛔ | — | identifiants butler (user) | — |
| Mise en vente | ⛔ | — | confirmation des licences tierces (user) | — |

## 🔎 Audit global (2026-12-18)
- [x] Sécurité : onze failles corrigées, dont une critique (`SECURITY_AUDIT.md`).
- [x] Bugs et scénarios croisés : or, équipement, défi du jour, Retour, dialogue du Reflet (`HANDOFF.md`, D.00).
- [x] Équilibrage : Mage, économie, simulations sur profils fixes (`BALANCE.md`).
- [x] Performance : quatre profils mesurés dans les deux rendus, mémoire en Ultra (`CHANTIER.md`).
- 🟡 Tout est vérifié automatiquement ; rien n'a été joué.

- 🟡 Coop « énigmes » : prime d'or à la victoire, comme au donjon partagé (proposition acceptée).
- 🟡 Coop : coffres partagés dans les deux modes, même tirage qu'en solo (proposition acceptée).
- 🟡 Coop : marchand dans les deux modes, même boutique qu'en solo, sans figer la partie (proposition acceptée).
- 🟡 Coop : connexion refusée entre deux versions différentes du jeu, avec message des deux côtés.

### Propositions (autres non commencées, accord de l'utilisateur requis)
| Priorité | Problème | Proposition | Bénéfice | Systèmes | Difficulté | Risque |
|---|---|---|---|---|---|---|
| **Indispensable** | Aucune partie complète jouée depuis la refonte | Séance de jeu guidée par la checklist, notes par monde | vrais chiffres de rythme et de difficulté | aucun | faible | aucun |
| **Indispensable** | APK jamais lancé sur un téléphone, NEXT jamais vu sur un PC modeste | Essai réel, puis réglage des profils Faible et Moyen | jeu jouable hors du PC de développement | `GfxProfile`, mobile | faible | aucun |
| **Indispensable** (avant vente) | Licences tierces non confirmées | Confirmer `godot/legal/` | vente possible | légal | faible | bloque la vente |
| Forte valeur | Boss du monde 7 : 3 à 5 min en équipement courant | Selon le jeu : baisser les PV par forme, ou allonger les ouvertures | fin de boucle moins longue | `Boss`, `GameData` | moyenne | boss trop faible en équipement max |
| Forte valeur | Écart ×2 entre Rôdeur et Paladin contre les boss, équipement max | Rendement décroissant de la volée à bout portant | choix de classe plus libre | `Player`, `Projectile` | moyenne | Rôdeur moins grisant |
| Optionnelle | NEXT Ultra : 10 à 15 M de triangles | Ombres des feux limitées aux plus proches | Ultra ouvert à plus de cartes | `GfxProfile`, `NextStage` | moyenne | ombres moins riches |
| Optionnelle | Jetons d'amis permanents, service sans TLS | Renouvellement du jeton, guide de mise en ligne | service exposable sur Internet | `server/friends` | moyenne | comptes à migrer |

## 🎨 Chantier du 2026-12-13 : combat, graphismes, NG+, mobile, refonte de NEXT
Détail, mesures, fiches et défauts restants : [`../CHANTIER.md`](../CHANTIER.md).
- 🟡 Attaque et tir vers la souris, OG et NEXT ; bouclier qui protège vraiment.
- 🟡 Profils graphiques Faible, Moyen, Élevé, Ultra, mesurés dans les deux rendus.
- 🟡 Choix de la boucle NG+ après la mort ; reprise de partie solo.
- 🟡 Mobile : Retour, écrans adaptés, éditeur de commandes, mini-carte. Jamais essayé sur un téléphone.
- 🟡 Mémoire vidéo de NEXT sur PC : 402 → 267 Mo après sept mondes.
- 🔨 Transformation artistique de NEXT : héros, ennemis, boss, obstacles et pièges refaits en réalisation, designs
  d'origine conservés. Tirs, mondes 4 et 7 et halos repris ensuite. Animations, interface et appels de dessin faits (🟡). Restent des effets et des défauts d'ambiance. **Non terminé.**

## 🛡️ Intervention majeure (2026-12-10/11) : équilibrage, mondes, NEXT 3D, effets de salle
✅ codé et vérifié automatiquement · 🟡 **reste à valider en jeu** · 🔨 partiel · ⬜ non commencé.
Aucun point ci-dessous n'a été validé par une partie jouée.

| Sujet | État | Reste à faire |
|---|---|---|
| Rééquilibrage général (joueur, monstres, coop) | 🟡 | jouer une run complète par classe ; valeurs et raisons : `BALANCE.md` |
| PV des boss : 2 400 / 4 200 / 6 800 puis, par forme, 2×6 000 / 2×8 600 / 3×8 400 / 3×10 800 | 🟡 | chronométrer les sept duels |
| Progression des monstres par monde (+55 % PV, +32 % dégâts par monde) | 🟡 | ressenti des mondes 4 à 7 |
| Map vide au lancement (génération vérifiée, 3 essais, synchro coop de la difficulté) | 🟡 | lancer solo et coop plusieurs fois |
| Dialogues de boss coupés à sa mort (solo, hôte, client) | 🟡 | tuer un boss pendant qu'il parle |
| Effets de salle : 23 (positifs et négatifs), nom, description, durée, bord coloré, coop | 🟡 | vérifier qu'ils se remarquent en combat |
| NEXT — 6 héros, 8 monstres, 7 boss modélisés et animés | 🟡 | juger les animations en combat |
| NEXT — 7 biomes + campement, camp de départ, piliers, horizon | 🟡 | lisibilité de chaque biome |
| NEXT — portes encadrées, seuils, chevrons, portail lumineux | 🟡 | coop avec un joueur en OG et un en NEXT |
| NEXT — caméra (cadrage du duel, bornée à la salle, secousses) | 🟡 | confort en combat |
| NEXT — HUD propre (orbe, barre, barres de vie 3D, flèches hors champ) | 🟡 | lisibilité en combat |
| NEXT — qualité basse / moyenne / haute, repli 2D si la 3D échoue | 🟡 | essai sur un PC modeste et sur téléphone |
| NEXT — modèles sculptés et peints (héros, monstres, boss) | 🟡 | sculptés par un outil maison (`tools/next_sculpt/`, œuvre originale) : formes fondues, plis, éclats de roche, creux ombrés. Style stylisé : pas le niveau d'un sculpteur professionnel |
| NEXT — un geste propre à chaque attaque de boss | 🟡 | `scripts/next/NextBossMoves.gd` ; annoncé aux clients coop (vérifié à 2 processus) ; lisibilité à juger en combat |
| NEXT — attaques des héros refaites, rythme ralenti | 🟡 | `scripts/next/NextHeroMoves.gd` : enchaînement de 3 coups par style, geste de tir par arme, UN geste par vrai coup (avant : plusieurs par coup). En NEXT seulement, coups ×1,5 plus longs (Assassin ×1,8, tirs ×1,4) à dégâts par seconde égaux. Les gros coups peuvent davantage toucher le plafond par coup des boss : à surveiller |
| Armes : un modèle 3D et un tir par arme, choix en pleine run | 🟡 | tromblon, sceptre laser, boomerang, perceur en main gauche ; touche C, molette, 1 à 5, clic du stick droit, bouton tactile, inventaire ; gardées dans la sauvegarde. En coop : tirage au sort avec la relique d'équipe (`net_find_gear`) |
| NEXT — décors sculptés | 🟡 | murs propres à chaque monde, piliers, portes, caisses, rochers, campement ; formes simples en Qualité 3D Basse |
| NEXT — réaction du décor, débris, flaques, lave, eau | 🟡 | caisses brisées, piliers qui s'effritent, gravats du mur, sol brûlé, flaques ridées (grottes, ruines, camp) |
| NEXT — niveaux de détail par distance | 🟡 | modèles simplifiés automatiquement, petit décor masqué au loin selon la Qualité 3D |

Outils de contrôle visuel : `tools/shot_next_actors.gd` (planche des modèles), `tools/shot_next_rooms.gd`
(salle / boss / départ / campement de chaque monde).

## ⚔️ Combat, NEXT 3D, boss, NG+ et interface (2026-12-11)
🟡 = codé et vérifié par tests automatiques, **pas encore joué**. Aucune ligne n'a été validée en partie.

| Sujet | État | Détail / reste à faire |
|---|---|---|
| Lancement de partie (Jouer ouvrait Progression) | 🟡 | cause : la page Progression n'était pas libérée et restait sous le jeu ; corrigé |
| Retour des menus : un seul historique | 🟡 | une fenêtre se ferme avant la page ; jamais de sortie de run par erreur |
| Attaque dirigée au clavier (ZQSD, J / K, stick) | 🟡 | remplacée le 2026-12-13 par la visée à la souris ; OG et NEXT ; touches réglables. Vérifié avec de vraies touches injectées ; aucune manette essayée |
| Curseur caché et retenu pendant le combat | 🟡 | vérifié fenêtré ; plein écran et deux écrans à essayer |
| Bouclier (six modèles, Guerrier équipé d'office) | 🟡 | garde, parade parfaite, garde brisée ; Maj / gâchette gauche ; butin, forge (« Garde »), inventaire, sauvegarde, coop |
| Formes de boss : 2 aux mondes 4 et 5, 3 aux mondes 6, 7 et Le Reflet | 🟡 | vie pleine, taille réelle, nouvelles attaques. Durée des duels à chronométrer |
| Armes NG+ (5) | 🟡 | NG+1 : Faucheuse, Marteau ; NG+2 : Arc, Sceptre ; NG+3 : Lame. En coop, au hasard avec la relique d'équipe |
| Plafonds d'amélioration par boucle : 10, 20, 30, 40, 50… | 🟡 | une ancienne sauvegarde ne dépasse pas son plafond ; coûts et monstres relevés. Courbe à juger en NG+ |
| Salle de boss éloignée | 🟡 | 1 200 cartes : jamais à moins de 3 salles du départ |
| Inventaire défilant par catégories | 🟡 | grille, fiche, équiper / ranger ; testé de 640×480 à 2560×1080 |
| NEXT — foulée, pas chassés, élan, posture de combat, esquive, surgissement et mort des monstres | 🟡 | `NextActor.gd` |
| NEXT — impacts selon la nature du coup, arrêt sur image, traînes, lueurs | 🟡 | `NextFx.impact` ; déduite à l'écran du tir ou du héros en train de frapper |
| NEXT — caméra : groupe, transformation et mort du boss, poussée des coups | 🟡 | suit le réglage « secousses » |
| NEXT — petite faune par monde, halo du héros | 🟡 | absent en Qualité 3D Basse |

Complété ensuite : pièces des boss transformés sculptées (les parties lumineuses restent des formes simples,
volontairement), neuf sons originaux (`tools/sfxgen`), encart d'effet de salle sous l'objectif, impacts coop attribués
au joueur qui frappe, `test_passives` aligné sur la valeur actuelle de la Frappe de l'ombre, APK refait.

Contrôles : `tools/check_combat.gd`, `check_boss_forms.gd`, `check_next_anim.gd`, `check_cursor.gd` (avec fenêtre) ;
planches : `shot_next_actors.gd -- <image> ng|boucliers|garde|formes2|formes3`.

## 🐞 Lot « bugs + HUD + donjon + Android » (2026-12-10) — PB1 à PB9
Tous **implémentés et vérifiés par tests** ; 🟡 = reste à valider EN JEU (voir `VALIDATION_CHECKLIST.md`).

| # | Sujet | État | Commit | Vérifié par |
|---|---|---|---|---|
| PB1 | Dialogues de boss superposés / portrait hors écran | 🟡 | `288dcdb` | captures 720p |
| PB2 | Mur secret (ébauche) → pierre fissurée + poussière | 🟡 | `288dcdb` | captures |
| PB3 | Portail de fin de monde persistant (retour dans la salle du boss) | 🟡 | `7681db5` | `check_portal` 9/9 |
| PB4 | Bombes : pose, mèche, avertissement au rayon exact, explosion par type, coop/NEXT | 🟡 | `673742c` | `check_bombs` 7/7 + captures |
| PB5 | Marchand : fermer → pause (manette) ; PNJ solide | 🟡 | `7681db5` | `check_merchant` (vraies touches Échap/Start/B) |
| PB6 | Portes invisibles en coop NEXT (2 postes en 3D) | 🟡 | `ded26aa` | `check_next_coop` hôte+client |
| PB7 | Mode coop « Énigmes » refondu (props dessinés, paires couleur+rune+nom, objectif dynamique) | 🟡 | `05ff9f0` | `check_puzzle_mode`, `check_next_puzzle` |
| PB8 | HUD refondu (PV « x / y », actions + recharges, boss à phases, équipiers + latence) OG/NEXT | 🟡 | `f49376c` | `check_hud`, `check_next_coop`, `check_mobile_ui` |
| PB9 | Monde vide intermittent (cause réelle) + poignée de main coop | 🟡 | `11cbee8` | tests de lancement |

Notes : en coop « donjon partagé », la mort du boss termine la session (victoire) → pas de portail
(choix de conception existant, PB3 = solo). Le mode « séparé » demandé = coop « Énigmes (salles
croisées) » ; jouable aussi hôte seul.

## 🧊 OG / NEXT (2D d'origine / rendu 3D) — Option A
**Principe (inchangé)** : OG reste le jeu complet et le DÉFAUT. NEXT = couche de rendu 3D
INDÉPENDANTE qui LIT la simulation 2D (mêmes règles, même réseau, mêmes sauvegardes). Aucun
sprite OG n'est remplacé ; aucune conversion massive.

> Historique. L’état actuel du NEXT est dans « Intervention majeure » plus haut.

**État au 2026-12-10, Phase 0** (avant : RIEN n'existait — aucun nœud 3D, aucun modèle) :
- ✅ **Sélection OG/NEXT** : Réglages › Vidéo › « Rendu » (`GameData.render_mode`, `settings.cfg`
  [video] render_mode ; clé absente = OG → réglages existants inchangés).
- ✅ **Pont simulation → rendu** : `scripts/next/NextBridge.gd` — instantané neutre (joueurs,
  ennemis, boss + garde/désespoir/phase/attaque/intro, projectiles, zones télégraphiées) ; conversion
  2D→3D unique (1 m = 64 px). Lecture seule.
- ✅ **Scène 3D Phase 0** : `scripts/next/NextStage.gd` — SubViewport à monde 3D propre, arène
  (sol à dalles PROCÉDURALES `next_floor.gdshader`, murs, piliers, braseros vacillants, brouillard),
  caméra 3/4 qui cadre le duel, zones de danger projetées au sol. S'active SEULEMENT en solo, dans
  la salle d'un boss ayant un modèle 3D ; sinon rien n'est créé. HUD OG conservé par-dessus.
- ✅ **Modèle 3D** : Roi Gobelin (monde 1) — low-poly procédural original (couronne à gemmes,
  massue cloutée, cape, yeux lumineux) ; héros (6 variantes de classe) ; sbires par type ; projectiles.
- ✅ **Animations 3D** procédurales pilotées par l'état : marche, respiration, frappe (armer/abattre),
  garde (bras croisés + dôme), désespoir (teinte + accélération), flash de coup, intro, disparition.
- Vérifié : compilation + logique d'activation/retour OG (`tools/check_next.gd`) + **capture rendue
  720p** (scène lisible). **NON joué en jeu.**
**Phases suivantes :**
- 🔨 Phase 0 (fin) : FAIT 2026-12-10 : chiffres de dégâts 3D (Label3D face caméra, réglage « chiffres de
  dégâts » respecté) ; **projectiles propres à chaque boss** (os, éclat de glace, boule de feu, roche
  de lave, étoile cerclée, lance de lumière, orbe de nuit, tir corrompu du Reflet ; flèches et
  critiques du héros ; ×1.3 pour l'esquive ; étiquette purement visuelle `boss_style`). RESTE (🟡) :
  jouer le duel complet en NEXT.
  *Terminé quand* : combat complet jouable sans perte d'information vs OG.
- ✅ Phase 1 (modèles) : FAIT 2026-12-10, TOUS les boss : **Roi Liche** (monde 2 : liche flottante, robe en lambeaux, crâne aux
  orbites glacées, couronne de fer, bâton à orbe, cercle runique ; capture 720p vérifiée), **Reine
  Démoniaque** (monde 3 : ailes membraneuses battantes, cornes, trident enflammé, queue) et **Roi Golem**
  (monde 4 : blocs de pierre moussue, fissures de lave qui s'embrasent en désespoir, démarche lourde,
  couronne de cristaux), **Aetherax** (monde 5 : spectre cosmique étoilé, orbes et anneau-serpent en
  orbite = la boucle) et **Le Créateur** (monde 6 : statue d'or sans visage, bras ouverts, auréole
  rayonnante qui tourne ; sa **Forme Finale** se transforme en place : ×1.6, or rosé, auréole magenta,
  caméra qui recule), **L'Ombre Primordiale** (monde 7 : l'ombre du Créateur, matière de nuit, lueurs
  violettes, lambeaux d'ombre en orbite) et **Le Reflet** (monde nocturne : TON héros, de ta classe,
  à taille de boss et corrompu en violet) ; captures 720p vérifiées. RESTE (🟡) : jouer chaque duel en NEXT.
- ✅ Phase 2 (code) : TOUTES les salles — FAIT 2026-12-10 : le pont expose le décor (`room_layout` statique :
  murs à portes, piliers, pièges ; `room_props` dynamique : herses, seuils verts, murs secrets, pics
  rétractables, sol qui s'effondre, caisses, coffres, butin, bombes) ; rendu `NextRoom.gd` (procédural,
  sans lumière par objet) ; mur sud bas + piliers translucides quand ils masquent le héros. Activation
  SALLE PAR SALLE, puis le même jour **marchand** (étal à auvent, fioles, lanterne), **casino** (bandit
  manchot maudit, rouleaux lumineux), **piédestal** (relique flottante, grisée tant que l'énigme tient),
  **dalles d'énigme** (couleur exacte de la simulation), **autel du pacte** (cornes, bougies éteintes une
  fois scellé), **portail** de sortie : plus AUCUN repli OG pour les types de salle actuels (un type futur
  non listé dans `ROOM_TYPES_3D` repasserait OG). Avant : boutique, trésor+énigme, pacte, portail
  → repli OG automatique (`room_supported`), aucune perte d'information. `tools/check_next_rooms.gd`
  (18 vérifs) FAILS 0 ; captures 720p (salles, boutique, trésor, pacte, portail). RESTE (🟡) : jouer.
- ✅ Phase 3 (code) : HUB en 3D — FAIT 2026-12-10 : `NextHub.gd` (procédural) via `NextBridge.hub_layout/
  hub_props` : 6 statues = le modèle 3D du héros de chaque classe sur socle, icône de classe (art du
  jeu) + nom ; anneau doré sur la classe choisie (pâle sur la statue proche) ; changer de classe
  reconstruit le héros 3D ; forge (âtre rougeoyant contre le mur ouest, enclume, forgeron qui martèle,
  gerbe d'étincelles à chaque achat) ; feu de camp vivant ; porte du donjon face caméra (halo vert
  renforcé à proximité, fondu si elle masque le héros). Le HUD du hub et le menu de forge (2D) restent
  par-dessus. `tools/check_next_hub.gd` (10 vérifs) FAILS 0 ; captures 720p. RESTE (🟡) : jouer.
- ✅ Phase 4 (code) : COOP « donjon partagé » en 3D — FAIT 2026-12-10 : hôte ET clients rendent leur
  réplique locale (positions déjà interpolées par la synchro : le rendu ignore le réseau) via
  `NextBridge.shared_layout/shared_props` (même contrat que les salles : murs ouverts devant les
  portes, piliers seedés, herses = portes verrouillées) ; héros « local » marqué (caméra/fondu suivent
  le sien) ; explosions rendues en 3D (`GameData.next_blasts`), l'onde de choc 2D en coordonnées écran
  étant coupée sous NEXT (solo aussi) ; style des tirs de boss transmis par le spawner réseau (avant :
  absent en coop, même chez l'hôte). Test RÉSEAU RÉEL 2 processus `tools/check_next_coop.gd` (client
  10 + hôte 7 vérifs)
  FAILS 0 sur plusieurs passes ; capture 720p client. **Bug coop corrigé au passage** (révélé par
  ce test) : équipe projetée dans la salle voisine dès l'apparition / renvoyée en arrière en salle sûre
  -> portes « armées » par porte (`SharedWorld._door_armed`, hystérésis 160 px) ; test_coop_net,
  test_coop_drop (shared_client_leave), test_coopevents FAILS 0. RESTE (🟡) : jouer à 2 sur 2 postes ;
  coop « énigmes » : voir ligne suivante.
- ✅ Coop « énigmes » (CoopWorld) en 3D (code) — FAIT 2026-12-10 : chaque poste rend la salle de SON
  héros (`NextBridge.puzzle_layout/puzzle_props`) : leviers (bras qui bascule, lampe rouge/verte),
  herses internes (s'enfoncent dans le sol à l'ouverture, numéro de la salle qui détient le levier),
  clé d'équipe, zone d'arrivée ; téléportation au boss -> salle de boss reconstruite, boss 3D. HUD coop
  passé en couche 5 (restait sous la 3D). `tools/check_next_puzzle.gd` (2 processus) hôte 11 + client
  11 FAILS 0, capture 720p. RESTE (🟡) : jouer à 2 sur 2 postes.
- ⬜ Mobile : NEXT désactivé par défaut sur Android (budget GPU) ; à réévaluer après mesures.

## 📱 Version mobile ANDROID
**Objectif réaliste** : Android 8+ (API 26 visé ; l'APK accepte dès API 24), arm64, appareils ~2019+ (Vulkan ; repli OpenGL ES 3
activé). Cible 60 i/s sur milieu de gamme en OG ; pas de promesse de compatibilité universelle.
**Étude de compatibilité (faite)** :
- Architecture : 100 % GDScript, aucune GDExtension/plugin natif → portable tel quel.
- Rendu : projet Forward+ ; mobile → méthode « mobile » + repli OpenGL3 (réglés). 2D en pixel art,
  shaders d'écran (post/brume) coûteux → coupés par défaut sur mobile (profil dédié).
- Mémoire : textures 2D lourdes (spritesheets HD, portraits) → à mesurer ; compression ETC2/ASTC
  activée pour l'import. Musiques OGG en streaming (OK).
- Écrans : base 1280×720 « canvas_items/expand » → s'adapte aux 18:9-21:9 ; orientation paysage.
  Zones sûres (encoches) : ✅ commandes tactiles ET HUD/menus/dialogues (couches ramenées dans la zone sûre ;
  effets plein écran exclus) — `tools/check_mobile_ui.gd`.
- Sauvegardes : `user://` = stockage privé de l'appli (aucune permission). Format ConfigFile
  identique au PC → transfert PC↔mobile ✅ (code de transfert, voir phase 6).
- Réseau : ENet UDP fonctionne (permission INTERNET ajoutée) ; coop LAN Wi-Fi possible ; service
  d'amis HTTP OK. Discord : désactivé sur mobile (processus externe impossible).
- Export : APK direct possible sans gradle ; **AAB (Google Play) exige le build gradle** + JDK/SDK.
**Phases :**
1. ✅ Audit de compatibilité (ci-dessus).
2. 🔨 Préparation projet/export — fait : preset « Android » (arm64, immersif, INTERNET/vibreur,
   paquet `io.ervan34.curseofthedepths`), réglages mobiles du projet (paysage, retour Android géré,
   rendu mobile + repli GL, ETC2/ASTC). Outillage (2026-12-10) : JDK 17 (Temurin 17.0.20) ✅,
   templates Android 4.7 ✅ (SHA-512 officiel vérifié), cmdline-tools ✅ (`C:\Users\<toi>\Android\Sdk`),
   keystore de DÉBOGAGE ✅, platform-tools 37.0.3 + build-tools 35.0.1 ✅ (2026-12-11).
   Premier APK debug exporté et signé (v2/v3), arm64, 85 Mo ; 🟡 à installer sur un appareil réel.
3. 🔨 Commandes tactiles — fait (`scripts/mobile/TouchControls.gd`) : joystick FLOTTANT analogique,
   pad d'attaque (tap = visée auto, glisser = visée), pad de tir si arme à distance, esquive/objet
   (recharge affichée)/bombe (compteur)/interaction, pause/carte/inventaire, tailles en MILLIMÈTRES
   (DPI), mode gaucher, opacité/taille, ÉDITEUR de disposition (glisser-déposer), retour haptique.
   Filtre du clic souris émulé (Player). Invites « appuie sur E » → nom du bouton tactile.
   **Zones sûres** (encoches, coins arrondis) : commandes placées dans `get_display_safe_area` (FAIT).
   ⬜ Reste : tester sur appareil, réglage fin des positions par défaut.
4. 🔨 Interface — fait : profil mobile au 1er lancement (texte 120 %, shaders/particules/lumières
   réduits, 60 i/s), options Fenêtre/Résolution masquées ; boutons de menu ≥ 48 dp (DPI réel),
   listes longues défilantes au doigt, 30 i/s hors action (menus/pause) ; GLISSER au doigt dans toute
   liste (forge, inventaire, réglages) même en partant d'un bouton (pas d'appui parasite) ; HUD en
   colonne (aucun chevauchement à 120 % ni avec un objectif sur 2 lignes), FPS en bas-gauche. 
   ⬜ Reste : essai sur appareil.
5. ⬜ Performances : profilage sur appareil (draw calls, overdraw des lumières 2D, particules),
   paliers de qualité auto selon le GPU, limite d'énergie (30 i/s en menu).
6. 🔨 Sauvegardes/multijoueur — fait : pause + sauvegarde de la run à la mise en arrière-plan,
   bouton Retour = Échap ; **transfert de progression PC↔mobile** (Réglages › Gameplay : code copié
   / collé via le presse-papiers, contrôle d'intégrité, ancienne progression gardée en `meta.cfg.bak`,
   relecture bornée ; `tools/check_transfer.gd` FAILS 0). ⬜ Reste : test coop Wi-Fi.
7. 🟡 Export APK debug (arm64, fait 2026-12-11) + distribution Wi-Fi LOCAL : `packaging/serve_apk_lan.ps1` (écoute IP LAN
   seule, liste blanche .apk, testé) + `packaging/android_firewall_rule.ps1` (TCP 8765, profil Privé,
   sous-réseau local). ⬜ AAB / signature release : keystore release à créer côté user.
8. ⬜ Tests sur appareils (au moins : 1 milieu de gamme 2020, 1 récent, 1 tablette).
9. ⬜ Publication Google Play (compte développeur, fiche, classification, politique de
   confidentialité) — ⛔ décision/compte user.
*Terminé quand* : une run complète jouée au tactile sur un appareil milieu de gamme à ≥ 50 i/s,
sauvegarde reprise après mise en arrière-plan, coop Wi-Fi 2 appareils OK.

## ✅ Fait
Solo : 6 classes (Guerrier/Assassin/Mage/Berserker/Rôdeur/Paladin), 7 mondes (rotation NG+),
génération de donjon, 8 types d'ennemis + 7 boss (+ Le Reflet en NG+) + dialogues (intros uniques + paliers NG+),
butin (caisses/coffres/pièces/cœurs), marchand, forgeron (upgrades méta), **reliques passives**,
armes (fusil/laser/boomerang) + objets actifs, réglages (audio/vidéo/remap/FR-EN),
sauvegarde (run + méta), minimap, éclairage, **audio par contexte** (boss/monde/menu/victoire/défaite,
+ EQ), système d'objectif, level design (piliers/pièges), crédits.
Coop LAN : Phases 1-5 (2-4 joueurs, salles séparées, boss commun, à-terre/revive/portage/tir ami,
génération de donjon, projectiles ennemis/boss synchronisés). Steam = câblé, non intégré.

## 🔧 Reste — faisable tout de suite (sans asset)
- ✅ Bombes (F) → explosion de zone (dégâts + auto-dégât), murs cassables, salles secrètes → coffre. FAIT.
- ✅ #1 Types de salles : DevilDeal (pacte : -PV/+reliques), Cursed (élite+récompense), Treasure (piédestal relique), Challenge (récompense). FAIT.
- ✅ #2 Hazards : poison (DoT), tourelles (tir), pics mobiles (on/off), sol qui s'effondre. FAIT.
- ✅ #3 Ennemis élite : +120% PV / +50% dégât / +15% vitesse / +30% taille, aura rouge pulsante, butin garanti. Chance montante (profondeur/NG+, plafond 25%) en salles normales/défi ; imposés en salle maudite ; répliqués en coop. FAIT.
- ✅ #4 Menu pause coop (n'immobilise pas la simulation partagée, quitte proprement) + navigation manette : focus initial sur tous les menus, surlignage du bouton focalisé, survol souris = focus. Réglages accessibles depuis la pause avec retour contextuel. FAIT.
- ✅ #5 Onboarding (écran de commandes au 1er campement, persisté `tutorial_seen`, rejouable via Réglages) + écran de stats de fin de run (monde/NG+, kills+élites, salles, or, dégâts subis, temps ; suivi dans GameData.run_stats). FAIT.
- ✅ #6 Localisation FR/EN complète (gameplay) : HUD, toasts coffre/relique/pacte, boutique, noms de salles (types + biome/préfixe procéduraux), textes coop, et intros de boss (lore traduit, twist « You are the curse » préservé). FAIT.
- ✅ #7 Équilibrage + patterns de boss variés : correction majeure du scaling NG+ des boss (était ×1.4 PAR monde = exponentiel dès la 1re descente ; désormais ×1.4 par PALIER NG+). Patterns signature par boss (visé/anneau/spirale/double anneau/charge/2ᵉ forme). Textures projectile SFML réintégrées (spritesheet orbe, blend additif). FAIT. (Fine-tuning classes/économie laissé au playtest.)
- 🟡 #8 Coop robustesse : anti-softlock sur déconnexion (levier auto-tiré → porte du voisin ouverte, réanimation annulée, perso figé retiré) + message dédié « hôte parti » + visée manette. FAIT & validé (2 instances). **Test réseau automatisé (2026-12-10)** : `tools/test_coop_drop.gd`
  (2 processus, localhost, vrais Main/NetManager/mondes coop), 4 scénarios FAILS 0 — invité qui QUITTE
  en pleine salle (mode énigmes) : leviers de sa salle tirés, portes de la salle de l'hôte OUVERTES,
  réanimation annulée, perso retiré, partie continue ; invité dont le processus est TUÉ : idem, détecté
  en ~9 s (délai ENet) ; mode partagé : perso retiré ; HÔTE qui quitte : invité ramené au menu avec
  l'écran « hôte parti », monde nettoyé, session fermée, pas de pause figée. Contre-épreuve (protections
  désactivées) = 9 FAIL. RESTE (gros chantier, reporté) : drop-in mid-donjon (incompatible avec le layout salle-par-joueur figé au départ) et migration d'hôte transparente (impossible en ENet client-serveur sans refonte).
- ✅ **Export builds Godot (Win/Linux)** : `export_presets.cfg` (presets « Windows Desktop » +
  « Linux », PCK embarqué = fichier unique) ; templates 4.7 installés ; builds générés dans
  `dist/windows/The Curse of the Depths.exe` et `dist/linux/The Curse of the Depths.x86_64`
  (ignorés par git). Rebuild : `Godot --headless --export-release "Windows Desktop" "../dist/windows/The Curse of the Depths.exe"`
  (idem « Linux »). Build Windows testé (démarre proprement). RESTE : **packaging itch.io** (butler
  + identifiants côté user).
  **Rebuild 2026-12-10** (code `827f403`) : Windows + Linux exportés, démarrage headless OK (Windows
  natif, Linux via WSL), écran de fin inclus, `tools/` exclu du pack. **Raccourcis F10 absents en
  release — prouvé** : 40 Mo de code des deux binaires identiques octet pour octet au template
  RELEASE 4.7 (et différents du template debug) → `OS.is_debug_build()` = faux → `dev_tools_enabled()`
  = faux. (Les binaires release ignorent `--script` : pas de sonde possible dedans ; la même sonde
  sur l'éditeur debug ouvre bien l'écran F10 → contrôle positif.)
  **Rebuild 2026-12-10 (2)** (code `c4c4885`, cohérence de run) : Windows + Linux ré-exportés, démarrent
  et quittent proprement (Windows natif, Linux via WSL), toujours identiques au template RELEASE (F10
  absent). Contenu PROUVÉ : le pack des deux binaires, ouvert depuis un projet vide, contient les
  nouveaux identifiants (`start_new_run`, `capped_relics`, `_confirm_restart_run`, `sandbox`…) —
  contre-épreuve : un identifiant inexistant n'est pas trouvé ; `tools/` absent du pack.

## 🎨 Reste — bloqué par de l'art (câblage prêt)
- ✅ Sprites Berserker/Rôdeur/Paladin + monstre mage (Sorcier) : basés sur du VRAI
  pixel-art (pack gratuit « Tiny RPG Character Asset Pack » de LuizMelo, Soldier & Orc).
  Sprites recadrés/mis au format 32×32 du jeu et différenciés par accessoire de
  silhouette (Berserker = cornes, Rôdeur = arc+flèche, Paladin = halo doré) + teinte.
  Sorcier = Orc (bâton-cristal + étincelles arcanes). Attribution ajoutée à CREDITS.txt.
  Statues du hub + forgeron + feu de camp = vraies textures. Classes rééquilibrées. FAIT.
- ✅ Anim states complets (idle/walk/attack/hurt/death) câblés depuis les packs (joueur, monstres,
  boss 2-6 : `GameData` jeux d'anims, `Player`/`Enemy`/`Boss` choix d'état). Matériaux de biome
  sol/mur = originaux procéduraux (`tools/gen_biome_mats.gd`).
- (Optionnel) icônes dédiées reliques/objets.

## 💸 Bloqué par des fonds
- Intégration Steam (lobbies online) — voir STEAM_INTEGRATION.md (GodotSteam + App ID).

## 💎 Améliorations confort (retours user)
- [x] Barre de vie de boss ; réveil de boss ressenti (secousse + vibration + son).
- [x] Vibration manette (dégâts, explosions, réveil boss) + réglage On/Off.
- [x] Vignette rouge « PV bas » (pulsante, discrète, bords seulement).
- [x] Assistance de visée à la manette (biais vers l'ennemi le plus proche dans l'axe).
- [x] Son de navigation de menu ; « Recommencer la run » dans la pause (solo).
- [x] Fondu de transition entre salles ; feedback « Salle nettoyée » (son + toast) ; poussière d'ambiance.
- [x] HUD : monde courant (Monde N/7 — biome), objet équipé (R) + recharge.

## 🐛 Polish & correctifs demandés (retours user, 2026-07)
- [x] Manette **configurable** : colonne manette dans l'écran Contrôles (remap boutons + persistance).
- [x] Textures pièces/caisses/clé **régénérées proprement en moteur** (nettes, comme les cœurs).
- [x] **Explication approfondie des classes** : panneau contextuel au campement (près des statues).
- [x] Parité SFML : **texte de combat flottant** (dégâts, +or, +soin) + **bandit manchot** (casino, salle boutique) portés.
- [x] **Coffre** : 2 frames (fermé/ouvert) → n'affiche plus les 2 ; passe au sprite ouvert à l'ouverture.
- [x] **Portes de salle** style SFML : barreaux ROUGES si bloquée, marqueur VERT au seuil si franchissable.
- [x] **Boss** : Boss_1/2 (spritesheets 8×4 fond noir) → extraction d'1 frame propre (fond retiré) ; boss 3-6 = portraits.
- [x] **Stuff conservé entre les mondes** (reliques/arme/objet/bombes/or) + **porte du spawn** (hub) remise à une taille propre + halo vert.
- [x] **Inventaire (TAB)** refait : panneau détaillé (classe+rôle, grille de stats colorée
  PV/or/dégâts/vitesse/armure/crit, équipement avec état objet actif ✓prêt/recharge,
  consommables, liste des reliques + effets). Fermeture qui marche EN PAUSE via Shortcut
  (TAB/Échap/Select) — avant, seul le bouton Fermer marchait.
- [x] **Sélection menu à la manette (PS4 & co)** : les actions `ui_*` de Godot ne recevaient
  la manette que par défaut (fragile) → le gameplay marchait mais « Sélectionner »/remap non.
  `GameData._setup_ui_nav()` (ré)ajoute explicitement, sans doublon, valider=Croix(A), annuler=Rond(B),
  directions=croix+stick gauche. + `Main` passé en `PROCESS_MODE_ALWAYS` : la capture de remap
  (`Main._input`) était morte quand l'arbre est en pause (Contrôles ouverts depuis la pause en jeu).
- [x] **Manette Switch 2 / récentes** : injection d'un mapping SDL best-effort par GUID
  (`_ensure_joy_mappings` dans GameData) pour les manettes Nintendo absentes de la base
  interne de Godot 4.7 → navigation menus + remap redeviennent possibles. Inventaire=Select,
  bombe=B ajoutés. LIMITE : la boucle de reconnexion Bluetooth (poignée de main HID) est
  côté moteur/SDL, non corrigeable en jeu → contournement = shim XInput (Steam Input / BetterJoy).
- [x] **HUD défilants** (options coupées corrigées) : helper `GameData.build_menu_panel`
  (panneau stylé, titre + Fermer fixes, ScrollContainer plafonné à l'écran + `follow_focus`
  manette). Appliqué au **forgeron**, à la **boutique**, aux **contrôles** et aux **réglages**
  (débordaient surtout en gros texte / daltonisme).
- [x] **Explications d'armes/objets** : `weapon_desc`/`item_desc` (FR/EN) affichées dans
  l'inventaire (pleine largeur) + infobulles au survol dans la boutique + fiche `GAMEPLAY_REFERENCE.md`.
- [x] **Hitbox / collisions** : la détection de dégâts est manuelle par distance ; plusieurs
  rayons étaient FIXES et ne suivaient pas la taille des ennemis. Corrigés : dégâts au CONTACT
  ennemi→joueur (solo & coop) via `Enemy.contact_dist()` = 18 + 15·_scale (base inchangée à 48,
  mais gros slime 60, petit 39, élite 57) → un gros ennemi touche désormais avec tout son corps ;
  tir ennemi→joueur resserré 40→30 px (rayon joueur+projectile ; avant on était touché sans
  chevauchement visible) ; forme de collision murale des ennemis échelonnée (`$Collision.scale`,
  vers le haut seulement) → les gros ennemis ne traversent plus les murs. Tirs joueur→ennemi et
  mêlée utilisaient déjà `get_bounds()` (échelonné) = OK.
- [x] **Patchnote complet** du portage : `godot/PATCHNOTE.md` (FR, crédité Ervan34).
- [x] **Audit sécurité + robustesse** (voir SECURITY_AUDIT.md) : failles RPC coop colmatées
  (net_hit hôte-seul + dégâts bornés, revive/carry restreints à l'hôte/porteur, classe/pseudo/
  projectiles bornés côté serveur) ; sauvegardes (réglages + méta) durcies contre la corruption
  (coercition de type + bornes, validées par test config corrompue). Chemins de crash vérifiés
  (null-deref IA, division, accès tableau, index RPC).
- [x] **Cinématique d'entrée de boss** : à l'activation (défi du Gardien), le boss joue une
  animation d'éveil (surgit + grossit avec rebond + rugissement/tremblement, ~2.6 s) pendant
  laquelle il est INVULNÉRABLE. Le boss dormant l'est aussi désormais → impossible de le tuer
  avant qu'il puisse riposter (`Boss._in_intro`/`start_intro`/`_intro_anim`, garde dans `take_damage`).
- [x] **Multijoueur temporairement désactivé** : le bouton du menu affiche « arrive dans une
  prochaine mise à jour » (`_show_multiplayer_soon`) au lieu d'ouvrir Héberger/Rejoindre. Tout le
  code coop reste en place (rebrancher `_show_multiplayer` pour réactiver).
- [~] **Régler tous les bugs** — passe de revue principale faite ; poursuivre au fil du playtest.
  **Passe 2026-12 (code récent P1/P2/P5/#11/reliques)** — 5 bugs trouvés et corrigés à la cause :
  (1) reliques de départ (perk « relique » + recette forge) **redonnées à chaque monde** en plus du
  stuff conservé → jusqu'à ~+3 reliques gratuites/monde (contraire à P3) ; (2) le re-don du stuff
  conservé **recomptait le succès « collection »** ; (3) **« Reprendre » perdait reliques et bombes**
  (non sauvegardées) → ajoutées à la sauvegarde de run, rétrocompatible et durcie (ids filtrés,
  bornes) ; (4) **coop** : invocations rattachées à la salle VOISINE (P1 incomplet : `home_room`
  non transmis au spawner réseau) ; (5) **coop** : télégraphe de garde/désespoir (P2) **invisible
  chez les clients** → rejoué par RPC. Test `tools/test_bugpass.gd` (20 checks) FAILS 0 — et
  4 FAIL sur l'ancien code (régression bien couverte). Non-régression 14 tests FAILS 0.
  **Coop (4)(5) testés en RÉSEAU RÉEL** : `tools/test_coop_net.gd` = 2 processus Godot (hôte +
  client, localhost, vrais Main/NetManager/SharedWorld) — le client REÇOIT la garde (halo + état),
  sa retombée pilotée par l'hôte, le désespoir, et le `home_room` d'une invocation : 12 checks
  FAILS 0 ; contre-épreuve sur l'ancien code = 4 FAIL côté client. Lancement :
  `... --script tools/test_coop_net.gd -- host` puis `-- client` (borné 60 s).
  RESTE : ressenti en vraie partie coop jouée (lisibilité de la garde côté invité).
- 🟡 **Passe cohérence de run (2026-12-10)** — implémenté + testé headless/réseau, à confirmer en jeu.
  (1) **Nouvelle run = monde 1** : régression de PORTAGE (le C++ remettait `m_loopCount = 0` dans
  `restart()`/« Recommencer ») ; le portage ne remettait jamais `loop_count` à 0 → après une mort,
  « Jouer » ou « Recommencer », on repartait au monde déjà atteint, mais seulement tant que l'appli
  n'était pas relancée. Point d'entrée unique `GameData.start_new_run()` (Jouer, mort → campement,
  Recommencer, run quotidienne). « Recommencer la run » demande désormais CONFIRMATION. L'écran de
  mort et le score gardent le monde atteint (reset au choix suivant). La victoire de monde progresse
  toujours. (2) **Run quotidienne** : démarrait au monde en mémoire → même graine, défi différent
  selon le joueur ; forcée au monde 1. (3) **Coop** : le monde est IMPOSÉ par l'hôte au lancement
  (`_do_start(seed, loop)`, borné) — avant, chaque poste générait depuis SA progression → désync
  possible ; vérifié en réseau réel (invité parti du monde 1, reçoit le monde 6).
  (4) **Bac à sable disque des tests** : `GameData.sandbox` (auto si `--script`, build debug ;
  JAMAIS levé par `dev_end`) bloque toutes les écritures de sauvegarde. Cause : `Main._ready` →
  `_show_menu` → `dev_end` levait `dev_run` posé par les tests → un test a écrit dans les vraies
  sauvegardes (run factice + 2 scores ; nettoyé, run factice mise de côté). Vérifié : 16 tests,
  sauvegardes identiques octet pour octet. `test_events` utilise le vrai joueur (24 SCRIPT ERROR
  masquées → 0) ; `test_coopevents` n'est plus aléatoire (reliques de départ neutralisées).
  Tests : `test_coherence` (19 checks) FAILS 0.
- [x] **Revue reliques (polish)** : les reliques à effet binaire (multishot/lifesteal/regen/greed)
  donnaient un ramassage MORT en doublon. `multishot` rendu **cumulable** (+2 projectiles/exemplaire) ;
  `random_relic(owned)` évite de re-donner une relique binaire déjà possédée (lifesteal/regen/greed),
  avec repli. Appelants solo câblés, coop inchangé. Test `test_relics` FAILS 0. (commit `1febc7c`)

## 🎯 Équilibrage, difficulté & correctifs (backlog priorisé — ajouté 2026-12)
> **Statut : PLANIFIÉ — rien d'implémenté ni testé ici.** Cette section liste des tâches
> *ajoutées à la roadmap*. Aucune case n'est cochée : elles le seront seulement après
> implémentation ET validation en jeu (pas de valeurs théoriques présentées comme des tests).
> Ordre = priorité décroissante.

- 🟡 **[P1 — Priorité élevée] Bug monde 4/7 : salle bloquée malgré ennemis tués / supplémentaires.**
  CORRECTIF IMPLÉMENTÉ + TESTÉ EN HEADLESS (commit `d2aebce`) — reste la validation en partie réelle.
  - *Description* : des monstres supplémentaires apparaissent mais la salle reste verrouillée. (Le bug
    n'était pas propre au monde 4 : il touche les mondes 3+.)
  - *Cause réelle trouvée* : `Enemy._clamp_to_room()` déduisait la salle du **x courant** via
    `room_index_at()`. Un ennemi poussé à x<0 (téléportation du **nécromancien** centrée sur un joueur
    collé au mur gauche, ou **invocation** décalée) tombait en « salle -1 » et était confiné hors écran,
    **inatteignable** → le groupe `enemies` ne retombait jamais à 0 → portes jamais ouvertes. Les
    tourelles (hypothèse initiale) sont hors de cause (ce sont des `ColorRect`, jamais dans `enemies`).
  - *Correctif* : champ `home_room` capturé au spawn (position alors valide) ; `_clamp_to_room` vise
    TOUJOURS cette salle ; les invocations héritent la salle de l'invocateur ; `_nearest_player` (coop)
    référence la salle propriétaire. Couvre aussi l'écart entre salles coop. Pas de contournement masquant.
  - *Tests faits* : `tools/test_roomclear.gd` (x poussé hors salle → toujours ramené dans `[40,1560]` ;
    invocation idem) = **FAILS 0** ; non-régression `test_events` / `test_bosshit` / `test_coopevents`
    = **FAILS 0**.
  - *Reste pour clore (DoD)* : valider **en partie réelle** monde 3+ avec nécromancien, sur plusieurs
    graines, en solo ET en coop (confirmer que la salle se franchit). Non vérifié en jeu à ce stade.

- 🟡 **[P2 — Priorité très élevée] Vie des boss : hausse ciblée + mécaniques (surtout boss finaux).**
  RÉSISTANCE FAITE + CALIBRÉE EN SIM (commit `bc1501a`) — reste la profondeur mécanique et la validation en jeu.
  - *Fait (résistance)* : rééquilibrage NON uniforme des PV dans `Boss.gd` (Gobelin 400→650, Liche
    600→1050, Reine 900→1800, Golem 1200→2800, Aetherax 2000→4800, Créateur 2600→7200, Ombre
    3200→11000 ; Le Reflet 2200→6500 +3000/boucle). Avant : un perso bien équipé tuait le boss final
    en ~14 s. Après (TTK **estimé** par `tools/sim_bosshp.gd`, DPS mesuré × facteur d'équipement) :
    8/10/14/19/28/36/47 s ; boss final 40-68 s selon la classe. Dégâts de boss **inchangés** (liés à P3).
    Tests : `test_bosssig` / `test_bosshit` FAILS 0.
  - *Fait (profondeur mécanique, commit suivant `37d80b1`)* : la difficulté des finals (Le Créateur 6,
    L'Ombre 7) et du Reflet NG+ ne tient plus qu'aux PV. **Fenêtres de GARDE télégraphiées** dès la
    phase 2 (halo bleu + popup GARDE/GUARD + sfx) : cycle ouverture↔garde où les dégâts sont réduits
    (×0,4) mais **jamais nuls** (boss toujours tuable, aucun softlock) — il faut apprendre à frapper
    les ouvertures ; ouverture plus courte en phase 3. **Phase de DÉSESPOIR** sous 15 % PV : patterns
    ~2× plus denses ET garde coupée (dernière ligne droite en DPS pur). Tests : `test_bossmech`
    (10 checks, invariants anti-softlock) FAILS 0 ; non-régression `test_bosshit`/`test_bosssig`/
    `test_boss_baked` FAILS 0.
  - *Reste à faire (validation)* : confirmer EN JEU le ressenti — rythme garde/ouverture lisible,
    désespoir tendu mais juste, durées visées tenues (solo ET coop) ; ajuster les facteurs
    d'équipement et les durées de garde si l'estimation diffère du vécu. Les TTK ci-dessus sont une
    ESTIMATION sim, PAS des combats joués.
  - *Description* : augmenter fortement les PV des boss, **par paliers individuels** (début /
    intermédiaire / avancé / final), PAS un multiplicateur uniforme. Les boss finaux doivent devenir
    de véritables épreuves. **Exigence explicite du user : la difficulté doit venir des mécaniques et
    de la résistance mettant le joueur à l'épreuve, pas d'une barre de vie interminable** — conserver
    phases, attaques variées et fenêtres d'opportunité.
  - *Systèmes concernés* : `GameData.boss_texture`/stats de boss, `Boss.gd` (PV, phases, patterns
    signature déjà en place : visé/anneau/spirale/charge/2ᵉ forme), scaling NG+ par palier (déjà
    corrigé #7), multiplicateur coop (nb de joueurs), barre de vie de boss.
  - *Dépendances* : **P1** (combats non bloqués) ; s'appuie sur **P3** (stats joueur encadrées) et
    **P4** (dégâts d'armes connus) pour calibrer, sinon on vise une cible mouvante.
  - *À faire* : recenser les PV actuels par boss ; estimer les DPS réels par classe au stade attendu
    (équipement/améliorations disponibles) ; fixer des PV par boss tenant compte de la durée de combat
    visée, des dégâts subis, des phases et du nombre de joueurs ; renforcer les mécaniques des boss
    finaux plutôt que gonfler seulement les PV (fenêtres de vulnérabilité, phases additionnelles).
  - *Critères de fin (DoD)* : durée de combat des boss finaux nettement allongée mais bornée (pas de
    « sac à PV ») ; impossible de tuer un boss final trop vite avec un perso bien équipé ; phases et
    fenêtres d'opportunité préservées ; équilibrage solo vs coop vérifié ; validé par simulation de
    dégâts **ET** combats réels en jeu ; sauvegardes/progression intactes.

- 🟡 **[P3 — Priorité élevée] Encadrement des statistiques selon mondes & niveaux.**
  PLAFONDS IMPLÉMENTÉS + TESTÉS (commit `a4f6e3c`) — reste la validation de l'équilibre ressenti en jeu.
  - *Fait* : les améliorations de forge n'avaient **aucun plafond** (farm d'or illimité → joueur trop
    fort trop tôt). Ajout d'un **niveau MAX par stat** (health 8/+160, damage 8/+24, armor 6/+18,
    speed 5/+60), achat refusé au plafond, `meta_bonus` écrêté (cap sans supprimer la valeur stockée),
    menu forge affiche « MAX ». **Crit plafonné à 75 %** (reste une chance, jamais garanti),
    **vitesse joueur plafonnée à 360 px/s** (jouabilité) — reliques/forge utiles jusqu'à la borne, pas
    dévaluées en-deçà. Pas de système de niveau/XP dans le jeu : la « progression » = profondeur de
    monde + forge (désormais capée) + reliques. Tests : `test_statcaps` FAILS 0 ; non-régression
    `test_forge` / `test_forge_ui` FAILS 0.
  - *Fait (2026-12-10)* : les reliques dont la stat est DÉJÀ au plafond (vitesse 360, crit 75 %) sont
    écartées du tirage (`Player.capped_relics()` → `random_relic(owned, capped)`, repli sur le pool
    complet si tout est exclu) : plus de ramassage « mort ». Test `test_coherence`.
  - *Reste à faire* : confirmer **en jeu** que la courbe de puissance reste exigeante à chaque stade et
    que les bornes choisies « se répondent » bien avec les PV boss P2 (cohérence joueur↔ennemis/boss) ;
    option à évaluer : plafonds **dépendant du monde** (plus bas tôt) plutôt que des plafonds globaux —
    non retenu pour l'instant car il affaiblirait des reliques légitimes en cours de run.
  - *Description* : contrôler la montée des stats joueur selon le monde atteint, le niveau, la
    progression réelle et les améliorations/équipements débloqués. Empêcher des stats excessives trop
    tôt, sans supprimer les améliorations légitimes ni rendre l'équipement inutile.
  - *Systèmes concernés* : stats joueur (PV/dégâts/vitesse/armure/crit), forgeron (upgrades méta,
    arbre de perks), reliques passives, cumuls d'équipement, scaling ennemis/boss (cohérence).
  - *Dépendances* : à caler conjointement avec **P2** (les plafonds joueur et les PV boss doivent se
    répondre) ; informe **P4** et **P5**.
  - *À faire* : étudier les courbes de stats actuelles par source (niveau, forge, reliques) ; définir
    des plafonds / limites cohérents là où c'est nécessaire ; vérifier que stats ennemis/boss restent
    alignées sur celles du joueur à chaque stade.
  - *Critères de fin (DoD)* : stats joueur ne dépassent plus les bornes prévues à un stade donné
    (vérifié) ; améliorations légitimes toujours ressenties ; équipement non dévalué ; cohérence
    joueur ↔ ennemis/boss confirmée ; sauvegardes non cassées.

- 🟡 **[P4 — Priorité moyenne] Équilibrage des armes & réduction des dégâts excessifs.**
  ARME DOMINANTE CORRIGÉE + MESURÉE (commit `dd3bd53`) — reste la validation en jeu.
  - *Fait* : DPS par arme mesuré via le vrai `shoot()` (`tools/sim_weapons.gd`). La **SHOTGUN**
    dominait (~2,5× la BASIC à bout portant, tous plombs au contact). Tempérée (cadence 0,8→1,0 s,
    4 plombs conservés) → ~2,0×. Spread final vs BASIC : SHOTGUN 2,01 / LASER 1,76 / PIERCER 1,13 /
    BOOMERANG 0,86 — aucune arme ne domine, chaque catégorie garde un rôle (shotgun = burst rapproché
    risqué, laser = longue portée sûre, perceur = transperce, boomerang = rebonds). Dégâts de base par
    classe **inchangés** (médiane 78, équilibrés à ±31 %, cf. `sim_balance`). **Pas de nerf général**
    (éviter le double emploi avec la hausse de PV boss P2). Non-régression `test_projvisual` FAILS 0.
  - *Fait (doc)* : `GAMEPLAY_REFERENCE.md` remis à jour depuis le code (classes, plafonds forge,
    armes, reliques, objets, PV monstres/boss, garde/désespoir).
  - *Reste à faire* : confirmer **en jeu** le ressenti (shotgun encore satisfaisante ?), vérifier les
    combinaisons arme+reliques (ex. multishot cumulable) et les objets actifs.
    Les DPS ci-dessus sont une ESTIMATION point-blank (hors portée/étalement réels), pas un combat joué.
  - *Description* : réexaminer les dégâts de toutes les armes, réduire si nécessaire pour éviter des
    combats trop faciles, vérifier les écarts de puissance entre classes et équipements, éviter qu'une
    arme ou combinaison domine tout, préserver l'intérêt des catégories d'armes et des styles de jeu.
  - *Systèmes concernés* : définitions d'armes (fusil/laser/boomerang/perceur…), dégâts de mêlée et
    de tir par classe, objets actifs, reliques modifiant les dégâts, infobulles `weapon_desc`.
  - *Dépendances* : **P3** (plafonds de stats) et **P2** (cible de vie des boss) pour ne pas
    rééquilibrer deux fois ; `GAMEPLAY_REFERENCE.md` à mettre à jour après coup.
  - *À faire* : tableau comparatif des dégâts par arme/classe ; identifier les dominantes ; ajuster à
    la baisse les valeurs aberrantes ; vérifier que chaque catégorie garde un rôle.
  - *Critères de fin (DoD)* : aucune arme/combinaison ne domine toutes les autres (vérifié par
    simulation de dégâts comparative) ; combats non triviaux ; styles de jeu distincts préservés ;
    durées de combat avant/après comparées ; `GAMEPLAY_REFERENCE.md` à jour.

- 🟡 **[P5 — Priorité moyenne] Résistance des monstres : hausse progressive adaptée.**
  PV RELEVÉS + MESURÉS (commit `37d80b1`) — reste la validation en jeu.
  - *Fait* : TTK mesuré (`tools/sim_enemyhp.gd`) montrait des monstres ordinaires tués en ~0,3-0,5 s
    à **tous** les mondes (quasi one-shot, résistance plate). PV de base relevés modérément (WALKER
    40→55, CHASER 30→45, SHOOTER 25→38, SLIME 60→85, SMALL_SLIME 20→28, NECRO 80→110, SORCERER 45→65 ;
    KAMIKAZE 15→20 = reste un bombardier fragile). Montée de **résistance par monde** renforcée
    (0,3→0,42), **dégâts** laissés à 0,3 (ne pas alourdir les dégâts subis). TTK équipé après : trash
    0,6-0,8 s, slimes 1,0-1,3 s, nécro 1,3-1,7 s, **croissant avec le monde** — plus de one-shot, flux
    toujours rapide, pas de combats interminables. Non-régression `test_roomclear` / `test_events` FAILS 0.
  - *Reste à faire* : confirmer **en jeu** que les hordes ne deviennent pas pénibles et que la coop
    (PV déjà ×nb joueurs) reste équilibrée. TTK = ESTIMATION, pas un combat joué.
  - *Description* : augmenter la vie des monstres ordinaires par monde/niveau pour qu'ils ne meurent
    pas trop vite, avec une montée progressive suivant la progression du joueur, sans transformer les
    combats en affrontements inutilement longs.
  - *Systèmes concernés* : PV ennemis par monde et par type, scaling de profondeur/NG+, ennemis élite
    (déjà +120% PV), réplication coop.
  - *Dépendances* : **P4** (connaître les dégâts réels des armes/classes avant de fixer les PV) et
    **P3** (stats joueur encadrées).
  - *À faire* : relever les PV ennemis actuels par monde ; définir une courbe de résistance tenant
    compte des DPS réels par classe ; vérifier que le TTK (time-to-kill) reste dans une fourchette
    agréable.
  - *Critères de fin (DoD)* : monstres ordinaires plus résistants mais TTK raisonnable (vérifié en
    jeu, pas en théorie) ; montée progressive cohérente avec la progression ; pas de combats
    interminables ; coop équilibrée ; sauvegardes/progression intactes.

> **Outillage de validation en jeu** : `VALIDATION_CHECKLIST.md` (scénarios par tâche) +
> **raccourcis de test F10** au menu principal (build debug seulement : classe / monde / cycle NG+
> / équipement nu-moyen-max / arme / difficulté → début du monde, devant le boss, ou Le Reflet).
> Run de test isolée : aucune sauvegarde écrite, état réel restauré au retour menu
> (`tools/test_devjump.gd` FAILS 0, fichiers de sauvegarde identiques avant/après).

> **Rappel validation (tâche #6 du cahier des charges)** : avant de déclarer l'une de ces tâches
> terminée, faire des simulations de dégâts par classe, comparer les durées de combat avant/après,
> tester les boss finaux avec un équipement représentatif, vérifier solo vs coop, vérifier les
> plafonds de stats, et confirmer que rien ne casse les sauvegardes. **Ne pas présenter des valeurs
> théoriques comme des résultats de tests en jeu.**

## ✨ Idées bonus (nouveaux systèmes)
- ✅ #9 Arbre de déblocages au forgeron (6 perks à prérequis : bombes/aimant/esquive/crit/relique/renaissance) ; run quotidienne (graine du jour, scorée) + classement local (12 jours) ; modificateurs NG+ (swift/tough/scarce/elites/greed, 1 de plus par palier). FAIT.
- ✅ #10 Companion (familier : allié qui frappe, débloqué au forgeron) ; +classe Paladin (tank régénérant) ; +arme Perceur (perforant) + objet Clignotement (téléport) ; succès locaux (8, toast + écran, câblage Steam préparé). FAIT.
- ✅ #12 Coop approfondi : couloir à 2 CHAMBRES par joueur (2 portes internes) ouvertes par les interrupteurs correspondants du voisin → coordination cross-salle en plusieurs étapes. FAIT.
- ✅ #13 Accessibilité : taille du texte (85/100/120/140%) appliquée aux menus + HUD ; filtre daltonien plein écran (protanopie/deutéranopie/tritanopie, shader). FAIT.
- ✅ Inventaire (TAB) : panneau récap (classe, PV/or, arme, objet, bombes/clés, reliques) ; bouton Fermer. Textures dédiées Sorcier/Nécromancien câblées (repli sorcerer.png/necromancer.png). Portail de fin de boss : E pour descendre au monde suivant (plus d'enchaînement auto). FAIT.
- 🟡 #11 Twist « tu es la malédiction » : APPROFONDI (commit `bccc2e9`). Base : dès le 2e cycle NG+
  (`is_curse_cycle`), les ennemis FUIENT et n'osent plus attaquer, le joueur est corrompu (aura
  sombre + teinte violette), bannière de révélation à l'entrée. **Ajouts** : (a) **corruption des
  salles** — `curse_taint` monte à chaque salle/prédation, l'ambiance vire au violet de plus en plus
  sombre (`curse_ambient`) ; (b) **prédation** — les créatures rattrapées sont DÉVORÉES au contact
  (popup, petit soin, retrait propre → la salle se nettoie, fini le fuyard inatteignable) ; (c)
  **révélation escaladée** — le sous-texte enfle monde après monde (`curse_banner`) ; (d) **issue
  finale** — vaincre le dernier monde en cycle-malédiction affiche « LA BOUCLE » (pas de fin ; on
  entre affronter son reflet) + succès secret `curse_ending_seen`. Loc FR/EN. Test `test_curse`
  (16 checks) FAILS 0. **Écran de fin DÉDIÉ** (décision user 2026-12) : `scripts/CurseEnding.gd` —
  fondu vers le violet, portrait du héros + son REFLET corrompu en miroir, 6 lignes révélées une à
  une (FR/EN, cohérentes avec le lore), pied de page « Cycle NG+N achevé · créatures dévorées »
  (nouveau compteur méta `curse_devoured`), nappe de l'Abysse ; tout appui = tout afficher, puis
  choix « Affronter ton reflet » / « Menu principal » (focus manette). Accessible via F10 (debug).
  Test `test_curse_ending` (22 checks, via le vrai `_on_completed`, FR/EN, séquence auto + skip)
  FAILS 0 ; capture rendue 720p vérifiée (tout tient à l'écran). RESTE : validation EN JEU du
  ressenti (rythme de corruption, prédation, durée/lisibilité de l'écran de fin).
  **Cohérence (2026-12-10)** : `curse_taint` = corruption du MONDE en cours (remise à 0 au monde
  suivant), désormais SAUVEGARDÉE avec la run (avant : effacée en quittant/reprenant) et bornée à
  `CURSE_TAINT_FULL` (au-delà, aucun effet). Test `test_coherence`.
- (Idée) Coop encore plus riche : énigmes cross-salle supplémentaires (base faite en #12).
