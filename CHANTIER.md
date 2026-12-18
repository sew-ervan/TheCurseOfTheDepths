# CHANTIER : combat, graphismes, NG+, mobile, refonte artistique de NEXT

Demande du 2026-12-13. Suivi **entre sessions** : à relire au début de chaque session, à mettre à jour avant chaque commit.

**Règles de clôture**
- ⬜ à faire · 🔨 commencé · 🟡 codé et testé automatiquement, pas joué · ✅ **confirmé en jeu par l'utilisateur**, jamais avant.
- Un lot 🟡 cite son test ou sa mesure. Un lot artistique 🟡 cite ses captures relues (avant/après), avec ses défauts restants.
- Le chantier NEXT n'est pas « terminé » tant que la liste « Défauts visibles » ci-dessous n'est pas vide.
- Ne pas refaire un lot 🟡 sans défaut noté.
- Tests et captures **en arrière-plan** : `--headless`, sinon fenêtre hors écran (`GameData.sandbox` s'en charge, ajouter `--position -8000,-8000`).

## RÈGLE PERMANENTE : préserver les designs d'origine

Les designs actuels des personnages, monstres et boss sont **bons et voulus**. On améliore leur **réalisation**, on ne les
réinvente pas. À conserver : concept, silhouette, traits distinctifs, thème, couleurs, univers.
À améliorer : modelé, proportions, volumes, détails, matières, vêtements et armures, armes et accessoires, visages, animations, effets.

Recréer un modèle de zéro n'est permis que s'il est techniquement inexploitable, trop faible pour être amélioré, infidèle au
concept d'origine, ou si sa structure empêche de bonnes animations. Même alors, son identité est respectée, et la raison est écrite ici.

**Fiche obligatoire avant de toucher à un modèle** (section « Fiches » plus bas) :
1. apparence actuelle (capture) ; 2. traits importants ; 3. ce qui doit être conservé ; 4. défauts précis de réalisation ;
5. amélioration faite, capture d'après, défauts restants. **Pas de fiche, pas de modification.**

## Lots

| Lot | État | Preuve |
|---|---|---|
| 1. Attaque et tir vers la souris, OG et NEXT | 🟡 | `check_combat`, `check_cursor` |
| 2. Profils graphiques Faible, Moyen, Élevé, Ultra | 🟡 | `check_gfx`, mesures ci-dessous |
| 3. Bouclier qui protège vraiment | 🟡 | `check_combat` |
| 4. Choix de la boucle NG+ après la mort | 🟡 | `test_launch` |
| 5.1 Mobile : Retour, historique, confirmations | 🟡 | `check_touch` |
| 5.2 Mobile : écrans adaptés | 🟡 | `check_touch` (3 formats), captures relues |
| 5.3 Éditeur de commandes tactiles | 🟡 | `check_touch` |
| 5.4 Mini-carte permanente | 🟡 | `check_touch` |
| 5.5 NEXT mobile : mémoire et fluidité | 🟡 sur PC, ⬜ sur téléphone | `tools/bench_memory.gd`, mesures ci-dessous |
| 5.6 Reprendre la partie (solo) | 🟡 | `test_resume` |
| 6. Compatibilité globale | 🔨 | tests relancés à chaque lot |
| 8. NEXT, transformation artistique | 🔨 étapes 1 à 5 au premier passage | étapes ci-dessous |

### Mesures des profils (PC, carte graphique puissante, 1280×720, `tools/bench_gfx.gd`)

| Monde 1 | Faible | Moyen | Élevé | Ultra |
|---|---|---|---|---|
| NEXT, temps GPU | 0,17 ms | 0,43 ms | 1,08 ms | 2,41 ms |
| NEXT, triangles | 114 k | 879 k | 2,45 M | 11,9 M |
| NEXT, mémoire vidéo | 81 Mo | 150 Mo | 293 Mo | 543 Mo |
| OG (monde 7), temps GPU | 0,07 ms | 0,09 ms | 0,27 ms | 0,28 ms |
| OG (monde 7), mémoire vidéo | 68 Mo | 74 Mo | 134 Mo | 134 Mo |

Mesures refaites le 2026-12-18, mondes 2, 4 et 7 (GPU, triangles, mémoire vidéo ; même PC) :

| NEXT | Faible | Moyen | Élevé | Ultra |
|---|---|---|---|---|
| Monde 2 | 0,20 ms, 237 k, 92 Mo | 0,50 ms, 571 k, 158 Mo | 1,31 ms, 1,5 M, 307 Mo | 2,81 ms, 9,9 M, 554 Mo |
| Monde 4 | 0,21 ms, 183 k, 92 Mo | 0,57 ms, 734 k, 175 Mo | 1,53 ms, 2,1 M, 329 Mo | 3,35 ms, 14,7 M, 563 Mo |
| Monde 7 | 0,18 ms, 87 k, 81 Mo | 0,50 ms, 608 k, 169 Mo | 1,28 ms, 1,4 M, 312 Mo | 2,81 ms, 9,5 M, 562 Mo |

Image complète : 0,75 à 1,02 ms en OG, 1,46 à 3,82 ms en NEXT (cible 16,6). Ce PC est puissant : ces chiffres ne disent
rien d'une machine modeste.

En OG, Ultra ne se distingue d'Élevé que par les particules, les ombres adoucies, plus de tirs lumineux et les ennemis
d'élite qui éclairent le sol : au repos, les mesures sont presque égales.

### Mémoire vidéo (PC, moteur mobile, 2400×1080, profil Moyen, sept mondes à la suite, `tools/bench_memory.gd`)

| | Avant | Cause corrigée | Avec les nouveaux modèles |
|---|---|---|---|
| NEXT, monde 7 (pic) | 402 Mo (426) | 268 Mo (291) | **267 Mo (288)** |
| OG, monde 7 (pic) | 313 Mo | 178 Mo | **178 Mo (180)** |

La baisse vient des images des mondes quittés, enfin libérées. La bibliothèque 3D découpée par famille (un seul boss et un
seul jeu de murs en mémoire) a absorbé des modèles plus détaillés (24 → 39 Mo sur disque) sans hausse. Aucune mesure sur téléphone.

## NEXT : transformation artistique (lot 8)

**Toutes les étapes ont eu un premier passage (🟡).** Reste à les juger en jeu ; les retours de l'utilisateur ouvriront le second passage.

| Étape | État |
|---|---|
| 1. Audit visuel complet (captures de chaque modèle et monde) | 🟡 fait, ci-dessous |
| 2. Direction artistique | 🟡 écrite, ci-dessous |
| 3. Personnages et ennemis | 🟡 premier passage, défauts restants dans les fiches |
| 4. Sept boss et boss final | 🟡 premier passage, idem |
| 5. Environnements, une identité par monde | 🟡 obstacles, pièges, sols, centre des salles, caisses et motifs muraux repris ; à juger en jeu |
| 6. Éclairages et effets | 🟡 reflets, contre-jour, tirs, halos, impacts, ondes, gerbes et colonne de transformation repris ; à juger en jeu |
| 7. Animations et sensations | 🟡 héros, monstres et boss repris ; à juger manette en main |
| 8. Interface NEXT | 🟡 élites, nom du lieu, textes du monde ; à juger en jeu |
| 9. Optimisation et cohérence | 🟡 mémoire et appels de dessin faits ; à mesurer sur téléphone |

### Audit (état d'avant, 2026-12-13)
- **Général** : allure de jouet en plastique, contour noir épais, matières sans relief, membres en capsules, mains en
  moufles, yeux réduits à des points blancs.
- **Héros** : casque en œuf et tabard plat (guerrier), visage et capuche grossiers (assassin), pas de visage (mage),
  barbe illisible (berserker), capuche confondue avec les cheveux (rôdeur), marteau et ailettes cubiques (paladin).
- **Ennemis** : os épais, robes uniformes, champignons et œil lisses.
- **Boss** : Roi Gobelin et Golem déjà réussis ; Créateur en cylindres, Aetherax en boules ; formes évoluées noyées
  dans une teinte unique.
- **Salles** : sol dominant, mondes monochromes où les ennemis se fondent, pièges plats, obstacles informes, tirs identiques.

### Direction artistique
Figurines de conte sombre, sculptées et peintes : volumes francs, silhouettes lisibles de haut, matières distinctes.
1. La silhouette et les couleurs d'origine priment sur tout détail ajouté.
2. Chaque matière se reconnaît à son reflet et à son relief (fer, cuir, tissu, os, peau), pas seulement à sa couleur.
3. Contour fin. Contre-jour de la couleur du monde pour détacher les acteurs du sol.
4. La lumière vive est réservée au danger et à la magie. Une teinte de boss ne doit jamais effacer ses matières
   (`NextKit.tinted` garde la clarté de chacune).
5. Un danger au sol est un mécanisme ou une substance, pas un rectangle de couleur.

### Défauts visibles
- [x] Tirs : une forme par lanceur (os, flèche d'os, crâne enflammé, comète), vert réservé au poison ; tirs de l'Ombre et du
  Reflet refaits. `tools/shot_next_actors.gd -- <image> tirs`.
- [x] Monde 4 : pierre chaude, mousse plus rare et plus terne. Monde 7 : sol ardoise, le violet ne reste que dans les veines.
- [x] Monde 2 : l'OG est lui aussi glacé (textures `ice`, musique `amb_ice`, Roi Liche). Le nom suit : « Glacier »
  (FR et EN), teinte de secours bleue au lieu de verte (`GameData`).
- [x] Salles vides au centre : rosace de dalles posée à plat (cercle de pierres en grotte et en ruines,
  `NextBiome._centre_piece`). Caisses : caisse cerclée, tonneau, caisse à croisillon et sac, tirées de la clé.
- [x] Piliers du monde 2 : colonne de crypte octogonale, givre, glaçons sur quatre faces, cristaux au pied. Monolithes
  du monde 7 : trois blocs décalés, veine qui les fend avec ses ramures, pointe brisée, éclat suspendu, gravats.
- [x] Anneau doré des élites et titre de salle au centre (étape 8, détail plus bas).
- [x] Aetherax, forme 2 : petite étoile à rayons enchâssée, or au lieu de blanc ; le dragon redevient lisible.
- [x] Halos : fondus avant leur contour (`next_halo.gdshader`) au lieu de disques à bord net.
- [x] Animations : reprises avec les nouveaux modèles (étape 7, fiche plus bas).
- [x] Éclat d'impact (`Fx.pop`) : étoile fondue face à la caméra (`next_pop.gdshader`) au lieu d'une boule à facettes.
- [x] Capes et écharpes : une toile plissée sur cinq os (`NextKit.cape`, `NextActor._drape`), qui pend selon la gravité et le
  vent. Avant, trois planches se dressaient au-dessus de la tête pendant l'esquive. Vérifié par `check_next_anim.gd`.
- [x] Monde 3 : croûte de lave craquelée au pied des aiguilles (`NextBiome.lava_crust`) au lieu d'un carré orange uni.
- [x] Cercles sous les boss (`NextActor._rune_disc`, `next_rune.gdshader`) : double trait fondu ponctué de runes, posé
  à plat, au lieu d'un tore émissif épais à bord net (six boss et l'Ombre). Audit A du 2026-12-15.
- [x] Pièges au sol (`NextRoom`), règle 5. Pics rétractables : la plaque reste en pierre, les bagues au pied des pics
  rougeoient comme du métal chauffé quand ils sortent (avant : tout le carré virait au rouge uni). Sol qui s'effondre :
  dalle de la pierre du monde, fendue de fissures brisées propres à chaque dalle (un maillage par dalle) ; avant la
  chute seules les fissures rougeoient et la dalle tremble, puis elle tombe et laisse un trou (avant : carrés sombres
  unis qui clignotaient en entier). Audit des sept mondes (salle et boss) : rien d'autre à reprendre.
- [x] Formes évoluées (`NextBosses.evolve`) : teinte de corruption ramenée de 0,6 à 0,28 par forme. Avant, en forme 3,
  tous les boss viraient au même brun (gobelin sans vert, golem sans mousse, Liche aux os bruns) ; après, chaque
  boss garde ses matières et la corruption se lit par la lueur et les pièces ajoutées. Planches `armes` : rien à reprendre.
- [x] Robes des deux lanceurs (`NextFoes._robe`, nécromancien et sorcier) : étole en deux bandes qui s'écartent
  vers le bas, frangées, avec un fermoir losange au col, au lieu d'un cadre rectangulaire posé sur le devant.
  Sculpture refaite ; les deux lanceurs sont entièrement sculptés (seule la cape déformable reste à part, voulu).
- [x] Motifs muraux (`NextBiome._wall_motif`), posés contre la face intérieure du mur : étais contreventés avec
  lanterne et filons en traînée de roche sertie d'or (monde 1, avant : petits cônes flottants), lave qui sort d'une
  bouche et ruisselle entre deux bourrelets de croûte (monde 3, avant : plaque lumineuse), lianes pendues à une
  corniche effritée (monde 4, avant : accrochées au vide), monolithe sur gradins à pointe et glyphes variés (monde 5,
  avant : quatre traits blancs), fanion à hampe, bande et pointes (campement). Coût : +5 à +10 appels par salle.
- [x] Gerbes (`Fx.burst`) : points fondus face caméra au lieu de cubes ; la poussière (couleur terne) devient des
  bouffées mates qui s'étalent, elle brillait comme de la magie. Colonne de transformation (`Fx.pillar`) : faisceau
  fondu (`next_beam.gdshader`), sans contour ni liseré au sol.
- [x] Ondes au sol (`Fx.ring`) : front fondu qui s'amincit en s'étendant, suivi d'un voile (`next_ring.gdshader`), au
  lieu d'un tore à bord découpé et d'épaisseur constante.
- [x] 900 à 1 400 appels de dessin par salle (étape 9, détail ci-dessous).

### Animations (étape 7)
Planches image par image avant et après (`tools/shot_next_motion.gd`) ; règles vérifiées par `tools/check_next_motion.gd`.

| Avant | Cause | Après |
|---|---|---|
| Pieds sous le sol pendant les fentes | aucun contact avec le sol | `_plant()` relève le corps dès qu'une semelle passe dessous |
| Armes et boucliers agités jusqu'au ciel en courant | bras chargé balancé comme un bras libre | balancier réduit, bâton tenu droit |
| Le monstre frappait 0,2 à 0,4 s avant son tir | geste calé sur le début de la préparation | l'armement est tenu tant que la préparation dure |
| Pose figée après l'impact | même clé répétée | élan qui se prolonge, puis retour |
| Jambes du mage à travers la robe | foulée entière sous un tissu rigide | foulée réduite de moitié |
| Esquive couchée au sol, recul en planche quand on est touché | bascule du corps entier | grande enjambée tête haute ; buste plié et pas en arrière |
| Bâton de la Liche et trident de la Reine vers le ciel ou dans le dos | gestes écrits sans le poignet | canal `w` : l'arme vise à l'impact, la massue et le trident touchent le sol |
| Champignon aplati en galette | trois écrasements cumulés | écrasement réduit, silhouette gardée |

### Appels de dessin (étape 9)
Décompte par famille : `tools/bench_draws.gd` ; temps par image : `tools/bench_gfx.gd`.
- Les ombres faisaient 70 % des appels : le soleil gardait les quatre cascades par défaut et redessinait les objets dans
  plusieurs d'entre elles. Une seule carte suffit, la caméra étant à distance presque fixe. Images identiques.
- Barreaux de herse et pointes de pics : un lot par forme (`Kit.lots`).

| Mesure (monde 3) | Avant | Après |
|---|---|---|
| Appels, même salle (3D seule, profil Élevé) | 793 | 492 avec la seule carte d'ombre |
| Appels, tous rendus (`bench_gfx`, Élevé / Moyen) | 1 250 / 1 076 | 840 / 785 |
| Triangles (Élevé) | 2,5 M | 1,3 M |
| Temps par image (Élevé / Moyen, PC de développement) | 2,31 / 1,90 ms | 2,17 / 1,79 ms |

### Profils Faible et Moyen, sept mondes (moteur mobile, 1280×720, `bench_gfx` moyenné sur 4 s, 2026-12-15)

| Monde | Faible : appels / triangles / vidéo | Moyen : appels / triangles / vidéo |
|---|---|---|
| 1 | 253 / 258 k / 77 Mo | 378 / 708 k / 136 Mo |
| 2 | 284 / 241 k / 84 Mo | 532 / 606 k / 139 Mo |
| 3 | 231 / 195 k / 83 Mo | 524 / 635 k / 150 Mo |
| 4 | 261 / 224 k / 85 Mo | 517 / **1 285 k** / 158 Mo |
| 5 | 251 / 201 k / 79 Mo | 515 / 459 k / 148 Mo |
| 6 | 194 / 102 k / 70 Mo | 595 / 615 k / 146 Mo |
| 7 | 193 / 92 k / 74 Mo | 592 / 678 k / 150 Mo |

Le monde 4 en Moyen doublait les triangles des autres. Cause : `Kit.bake` fusionnait tout le décor d'une salle en un
maillage neuf, ce qui effaçait les réglages des menues pièces (`Deco.part` : pas d'ombre, effacées au loin). Les
266 cailloux et gravats sculptés de l'Abîme (210 k triangles) étaient dessinés partout, et une seconde fois dans les ombres.
Elles sont maintenant fusionnées à part, par carreau de 6 m (la portée se mesure au centre de chaque lot), sans ombre.

| Après correction | Faible | Moyen |
|---|---|---|
| Monde 1 | 254 appels / 244 k | 387 appels / 603 k (708 k avant) |
| Monde 4 | 266 appels / 179 k (224 k avant) | 532 appels / **739 k** (1 285 k avant) |

Mémoire vidéo inchangée ; captures relues, menus éléments toujours visibles. Aucune mesure sur téléphone.

Mémoire, descente complète des sept mondes (`bench_memory`, moteur mobile, 2400×1080, après la correction) :

| Pic de mémoire vidéo | Faible | Moyen |
|---|---|---|
| NEXT | 211 Mo | 291 Mo (monde 7 : 268 Mo ; 288 et 267 Mo à la mesure précédente) |
| OG | 178 Mo | 180 Mo |

Aucun nœud orphelin, mémoire stable du monde 3 au monde 7 : pas de fuite. Une première descente NEXT Moyen s'est arrêtée
au monde 5 sur « LLVM ERROR: out of memory » (compilateur de shaders du pilote graphique) ; non reproduit à la seconde,
machine à 20 Go libres. À surveiller sur téléphone, où la mémoire est bien plus courte.

Reste possible : les contours des acteurs projettent aussi une ombre (environ 100 appels). Non fait : il faudrait doubler
leurs nœuds pour un gain négligeable sur PC. À revoir seulement si un téléphone reste lent.

### Interface (étape 8)
Règles vérifiées par `tools/check_next_ui.gd` ; captures avec `EVENT`, `ATTENTE`, `TEXTES` et `OG` (`tools/shot_next_rooms.gd`).

| Avant | Cause | Après |
|---|---|---|
| Anneau d'élite jaune uni, pris pour une zone de danger | tore lumineux à bord net | deux filets d'or usé, des crans, lueur fondue (`next_elite.gdshader`) |
| Pointes de couronne plantées dans le casque, absentes sur l'œil et le champignon rouge | même position pour toutes les têtes | vraie couronne à bandeau, réglée pour chaque monstre (`NextFoes.CROWN`) |
| Nom du lieu écrit sur le héros à l'entrée | posé à 40 % de la hauteur | en haut, sous l'objectif et l'encart d'effet, en OG et en NEXT ; affiché aussi en donjon partagé |
| Parade, garde brisée, or ramassé, énigme : rien en NEXT | textes posés dans la 2D masquée | `GameData.next_texts`, dessinés par `NextHud` ; les chiffres de dégâts ne sont pas doublés |
| Un message bref coupé trop tôt | la minuterie du précédent l'effaçait | seul le plus récent s'efface |

### Fiches
Captures avant et après comparées à chaque fois (`tools/shot_next_actors.gd`, `GROS_PLAN=1` pour un modèle par case).
Aucun modèle n'a été remplacé par un autre design.

| Modèle | Traits conservés | Défauts corrigés | Reste à faire |
|---|---|---|---|
| Guerrier | heaume à fente, plumet rouge, tabard bleu à croix d'or | casque en œuf, tabard plat, armure sans plaques | |
| Assassin | capuche et tenue noires, liserés violets, dague | visage et capuche confondus, pas de sangles | yeux peu visibles de haut |
| Mage | chapeau pointu étoilé, longue barbe, bâton à cristal | pas de visage, robe en cône | plis de la robe |
| Berserker | casque à cornes, barbe rousse, fourrure, hache | barbe en bloc, muscles absents, tête baissée | |
| Rôdeur | capuche verte à plume, tunique à pans, arc | cheveux et capuche confondus | |
| Paladin | armure blanche et or, ailettes, marteau, tabard rouge | ailettes et marteau cubiques | |
| Gobelin | peau verte, grandes oreilles, casque de fer, hachoir | gilet simple, visage plat | |
| Squelettes | crâne, casque de cuivre ou capuche, bouclier de bois | os trop épais, côtes en anneaux, pas de mâchoire | |
| Œil volant | globe, iris orange, ailes rouges | surface lisse | |
| Champignons | chapeau à pois, rouge ou violet, dents | chapeau et pied lisses | |
| Élites | couronne de pointes dorées, cercle doré, taille ×1,3 | pointes flottantes ou cachées, cercle plat | |
| Nécromancien | robe verte et noire, orbe au crâne, os | robe uniforme | |
| Sorcier | robe et chapeau violets, bande d'or, orbes roses | robe uniforme | visage très sombre |
| Roi Gobelin | ventre, couronne, masse à pointes | crânes seulement : modèle déjà bon | |
| Roi Liche | couronne, orbe, robe | épaules et robe nues | |
| Reine | cornes, ailes de chauve-souris | visage, cheveux et cuirasse absents | |
| Golem | blocs de pierre, cœur doré | rien changé : modèle déjà bon | |
| Aetherax | dragon astral lové, orbe | corps en chapelet de boules ; orbe de la forme 2 blanc et cachant le torse | |
| Créateur | halo, sphères en main, ailes, robe | torse et bras en cylindres | |
| Ombre | couronne, soleil noir, bras multiples | gueule du torse plate | |
| Formes évoluées, Reflet | pièces ajoutées et couleur de chaque forme | teinte unique qui effaçait les matières | teinte 0,28 par forme au lieu de 0,6 (forme 3 : ~48 % au lieu de 84 %) : os, mousse, or et robes reviennent |
