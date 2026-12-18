# Équilibrage — refonte du 2026-12-10/11

Valeurs du code et raisons des choix. Les durées sont des **estimations** de `tools/sim_bosshp.gd`
et `tools/sim_enemyhp.gd` (solo, difficulté Normale, 60 % du temps passé à frapper).
**Aucune n'a encore été mesurée en partie jouée.**

## Pourquoi les boss mouraient trop vite : cinq causes, pas un manque de PV
1. Coop : la mêlée touchait **à chaque image** pendant toute l'animation, au lieu d'une fois par coup.
2. Un projectile perçant retouchait la même cible **à chaque image**.
3. Œil Multiple : les tirs latéraux infligeaient **100 %** des dégâts (jusqu'à ×7 au contact).
4. Surcharge, reliques, forge et critiques se **multipliaient** sans rendement décroissant.
5. Aucune limite de dégâts par coup : un pic de dégâts sautait une phase entière.

Gonfler les PV seuls aurait puni les équipements faibles sans gêner les plus forts. On a donc corrigé
les causes, borné les pics, **puis** relevé les PV.

## Les sept boss (Normal, boucle 1)
| Boss | PV avant | PV | Dégâts avant | Dégâts | Durée, équipement courant | Durée, équipement max |
|---|---|---|---|---|---|---|
| Roi Gobelin | 650 | **2 400** | 15 | 15 | 46–83 s | 17–23 s |
| Roi Liche | 1 050 | **4 200** | 20 | 20 | 61–124 s | 20–25 s |
| Reine Démoniaque | 1 800 | **6 800** | 25 | 25 | 56–117 s | 24–31 s |
| Roi Golem | 2 800 | **10 000** | 30 | 30 | 72–139 s | 28–42 s |
| Aetherax | 4 800 | **14 500** | 40 | 38 | 83–169 s | 31–55 s |
| Le Créateur (2 formes) | 7 200 | **2 × 10 500** | 45 | 43 | 118–228 s | 52–101 s |
| L'Ombre Primordiale | 11 000 | **27 000** | 50 | 48 | 138–265 s | 56–127 s |

- Les dégâts des trois derniers **baissent** un peu : le combat dure plus longtemps, la marge d'erreur
  doit suivre.
- Reflet : 24 000 PV + 9 000 par boucle (avant 6 500 + 3 000).
- Facile ×0,75 · Difficile ×1,35. Coop, PV de boss : ×1 / 1,8 / 2,6 / 3,4 ; monstres : ×1 / 1,4 / 1,8 / 2,2.

### Pour que la durée ne soit pas du remplissage
- Un coup ne retire jamais plus de **5 %** des PV max (`HIT_CAP_PCT`).
- **Trempe** : au-delà du débit prévu pour le combat (après une réserve de 6 %), l'excédent compte pour
  25 %. Un équipement normal ne la rencontre presque pas.
- Changement de phase : 1,6 s d'invulnérabilité, puis **2 s d'ouverture à ×1,25**.
- Six sbires vivants au maximum ; récompense à chaque phase ; rage à 80–220 s selon le boss.

## Le joueur
| Réglage | Avant | Après | Raison |
|---|---|---|---|
| Critique, plafond | 75 % | 60 % | il redevient une chance |
| Critique, multiplicateur | ×2 | ×1,8 | pic réel sans doubler le débit |
| Frappe de l'ombre | ×2,6 | ×2,5 | |
| Surcharge, tir | ×1,5 | ×1,3 | |
| Tirs latéraux d'Œil Multiple | 100 % | 45 %, 3 exemplaires max | supprime le ×7 |
| Arme de tir trouvée par une classe de mêlée | 100 % | 75 % | elle frappe déjà en mêlée |
| Bonus de dégâts cumulés | linéaires | rendement décroissant (`soft_damage`) | la progression reste utile sans exploser |
| Guerrier / Assassin / Paladin, dégâts | 22 / 21 / 20 | 23 / 24 / 21 | la mêlée perdait le bug qui la portait |
| Assassin, PV | 58 | 60 | |

## Les monstres (PV et dégâts de base)
| Monstre | PV | Dégâts |
|---|---|---|
| Gobelin | 55 → 72 | 10 |
| Squelette guerrier | 45 → 58 | 15 → 13 |
| Squelette archer | 38 → 50 | 10 |
| Œil kamikaze | 20 → 26 | 40 → 34 |
| Champignon | 85 → 108 | 10 |
| Petit champignon | 28 → 34 | 5 → 6 |
| Nécromancien | 110 → 140 | 15 → 14 |
| Sorcier | 65 → 85 | 15 → 14 |

Progression par monde : **+55 % de PV et +32 % de dégâts** (`enemy_hp_curve` / `enemy_dmg_curve`), puis
+30 % / +18 % par monde en NG+. Exemple, gobelin : 72 PV au monde 1, 190 au monde 4, 309 au monde 7 ; il tombe en 0,8 s
puis 1,3 s avec l'équipement attendu.

## Formes de boss et plafonds NG+ (2026-12-11)
- PV PAR FORME : monde 4 : 6 000 ×2 ; monde 5 : 8 600 ×2 ; monde 6 : 8 400 ×3 ; monde 7 : 10 800 ×3 ; Le Reflet :
  10 000 + 3 600 par boucle, ×3. Ces valeurs remplacent celles données plus haut pour ces boss.
- Améliorations permanentes : plafond 10 × (boucle atteinte + 1). Monstres en NG+ : +45 % PV et +24 % dégâts par boucle.
- Aucune de ces valeurs n'a encore été éprouvée en jeu.
- Reliques de départ en NG+ : 3 par palier choisi, 9 au plus (`GameData.start_relics`), pour partir directement dans une
  boucle élevée sans équipement ridicule. Jamais éprouvé en jeu.

## Audit du 2026-12-18 : durées de boss recalculées
`tools/sim_bosshp.gd` ne comptait plusieurs formes que pour le Créateur (2), alors que le jeu en donne 2 aux mondes 4-5
et 3 aux mondes 6-7 (`Boss.form_count`). Les durées des mondes 4 à 7 publiées plus haut étaient donc **sous-estimées**.
L'outil suit désormais `form_count`, la garde (`_has_guard`), les 3 s de transformation, et ne joue les trois phases par
seuils que pour les boss à une forme. Estimations, Normal, solo, 60 % du temps à frapper (fourchette : classe la plus
rapide – la plus lente) :

| Boss (PV par forme × formes) | Équipement courant | Équipement max |
|---|---|---|
| Roi Gobelin (2 400) | 46–76 s | 15–20 s |
| Roi Liche (4 200) | 61–110 s | 19–24 s |
| Reine Démoniaque (6 800) | 56–110 s | 22–31 s |
| Roi Golem (6 000 × 2) | 83–169 s | 36–49 s |
| Aetherax (8 600 × 2) | 99–199 s | 39–69 s |
| Le Créateur (8 400 × 3) | 143–273 s | 61–117 s |
| L'Ombre Primordiale (10 800 × 3) | 170–315 s | 73–147 s |

*(Tableau calculé avant le réglage du Mage ci-dessous ; il était déjà sur profils fixes, donc reproductible.)*

### Mage : 60 → 70 PV, 24 → 28 dégâts (appliqué)
Les chiffres « 137 contre 200 » et « 280 contre 322 » publiés ici le même jour étaient **faux** : `sim_balance` et
`sim_weapons` lisaient la progression réelle de la machine, dont une relique de départ tirée au hasard. Les outils
passent désormais par `tools/sim_profile.gd` (débutant : rien ; intermédiaire : améliorations 4, maîtrise 2 ;
expert : améliorations 10, maîtrise 5, rune de puissance).

| Mesure (Normal, solo) | Avant | Après | Repère |
|---|---|---|---|
| DPS débutant | 60 | 70 | Rôdeur 77, Guerrier 59 |
| PV effectifs débutant (PV + armure × 5) | 60 | 70 | Assassin 90, Rôdeur 102 |
| Roi Gobelin, sans bonus | 76 s | 66 s | Guerrier 65, Paladin 68, Rôdeur 51 |
| L'Ombre Primordiale, équipement courant | 315 s | 288 s | Guerrier 286, Paladin 297 |
| L'Ombre Primordiale, équipement max | 86 s | 84 s | Rôdeur 73, Assassin 102 |

Raison : il était à la fois le plus lent contre le premier boss et le plus fragile, sans aucune armure. Il reste le
plus fragile des six ; l'effet s'efface en équipement max, où il était déjà deuxième.

### Classes, trois profils (DPS mesuré en moteur, à bout portant)
| Classe | Débutant | Intermédiaire | Expert |
|---|---|---|---|
| Guerrier | 59 | 107 | 210 |
| Assassin | 88 | 187 | 356 |
| Mage | 70 | 131 | 301 |
| Berserker (PV bas) | 76 (101) | 130 (175) | 252 (338) |
| Rôdeur | 77 | 174 | 403 |
| Paladin | 56 | 104 | 201 |

À bout portant, les trois flèches du Rôdeur touchent toutes : son chiffre est un maximum. **Non corrigé** : il reste
la classe la plus rapide contre les boss en équipement max (73 s contre 147 s au Paladin). À confirmer en jeu.

### Armes (Mage débutant avant réglage, à bout portant)
Base ×1,00 · fusil à pompe ×1,94 · laser ×1,68 · perceur ×1,08 · boomerang ×0,82. Le fusil perd son avance dès que la
gerbe s'ouvre ; le boomerang rebondit sur les murs, ce que la mesure à bout portant ne compte pas. Aucun réglage changé.

### Or et progression permanente
**Défaut corrigé** : l'or porté était reversé en entier au campement à chaque monde, donc compté jusqu'à sept fois.
Seul l'or gagné dans le monde l'est désormais. `tools/sim_economy.gd` (trois descentes par monde, salles réelles, tout
est vaincu et ramassé, rien n'est dépensé) donne par monde : 301, 437, 588, 658, 945, 908, 1 039.
Coûts : déblocages 1 510 ; les cinq améliorations au niveau 5 : 3 825 ; au niveau 10 : 14 025.

| Descente jusqu'au | Or versé (avant) | Déblocages | Niveau 5 partout | Niveau 10 partout |
|---|---|---|---|---|
| monde 1 | 301 (301) | 5,0 descentes | 12,7 | 46,6 |
| monde 3 | 1 326 (2 365) | 1,1 (0,6) | 2,9 (1,6) | 10,6 (5,9) |
| monde 7 | 4 876 (15 991) | 0,3 (0,1) | 0,8 (0,2) | 2,9 (0,9) |

Rien ne change pour un débutant. Un joueur qui finit la boucle payait presque **toute** la forge en une descente ; il lui en
faut trois. Prix inchangés : à revoir seulement si la progression paraît trop lente en jeu.

**Constats, non corrigés (à trancher avec l'utilisateur)** :
- Écart entre classes contre les boss : jusqu'à ×2 en équipement max (Rôdeur, Paladin).
- Monde 7 en équipement courant : 3 à 5 minutes pour le seul boss ; à confirmer en jeu avant toute baisse de PV.

**Coop « énigmes », prime de victoire (ajoutée à la demande de l'utilisateur)** : 40 + 15 × monde (40 au monde 1, 130 au
monde 7), comme au donjon partagé ; le mode ne rapportait rien. Formule unique : `GameData.coop_win_gold()`.

**Coffres en coop (ajoutés à la demande de l'utilisateur)** : mêmes emplacements et même tirage qu'en solo (`ChestLoot.gd`) :
45 % relique, 27 % arme ou bouclier pas encore possédé, 18 % objet, 10 % soin, plus 10 à 30 or (20 à 50 si doré).
- Donjon partagé : une salle normale sur quatre, un ou deux au trésor, un après un défi, deux après une salle maudite.
  Un coffre ouvert sert **toute** l'équipe, chacun avec son propre tirage : pas de course au coffre.
- Ils remplacent les 45 % de chances d'arme sans coffre. Par monde et par joueur (calcul, huit salles normales) : environ
  1,2 pièce d'équipement au lieu de 0,8. La relique d'équipe du trésor (le piédestal du solo), du défi et de la salle
  maudite est gardée : la coop reste un peu plus riche en reliques que le solo après un défi.
- Énigmes : un coffre par salle, derrière les deux herses, donc un tirage par joueur présent.

**Marchand en coop (ajouté à la demande de l'utilisateur)** : mêmes articles et mêmes prix qu'en solo (`ShopPanel.gd`), chacun
paie avec son or. Donjon partagé : salle de la boutique et « Marchand errant ». Énigmes : un par salle, dans la chambre du coffre.
- Retirés : les bombes (impossibles à poser en coop) et, en énigmes, le Clignotement (il traverse les herses).
- Or disponible en donjon partagé, toutes salles faites, par joueur et par monde (calcul de `test_coop_merchant`, 200 cartes
  par monde) : 121, 133, 150, 166, 183, 197, 211, soit **deux à trois achats**. Le solo en donne 301 à 1 039 : les ennemis y
  lâchent de l'or, pas en coop. Énigmes : 10 à 30 or par coffre (20 à 50 si doré), donc environ un achat par monde à deux.
  Prix inchangés ; à revoir si la boutique paraît trop chère en jeu.
- Gardés : les 30 PV rendus à l'entrée de la boutique, les 20 PV et 12 à 20 or du « Marchand errant ».
- Les PV max achetés passent désormais au monde suivant en coop, comme les armes et les reliques.
