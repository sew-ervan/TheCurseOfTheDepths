# The Curse of the Depths — Référence de jeu

Fiche mémo (valeurs réelles relevées dans le code, MAJ 2026-12 — après l'équilibrage P2-P5).
Aussi visible en jeu : descriptions dans l'inventaire (TAB) et infobulles au survol dans la boutique.
Les valeurs ci-dessous sont celles du **code** ; les durées de combat éventuellement citées
ailleurs (ROADMAP, BALANCE_REPORT) sont des **estimations de simulation**, pas des mesures jouées.

## Classes (stats de départ)

| Classe | PV | Dégâts | Vitesse | Armure | Crit | Particularité |
|--------|----|--------|---------|--------|------|---------------|
| **Guerrier** | 185 | 22 | 165 | 15 | 5 % | Polyvalent robuste, débutant |
| **Assassin** | 70 | 15 | 250 | 4 | 22 % | Seule classe avec **esquive** (Espace) |
| **Mage** | 58 | 21 | 200 | 0 | 10 % | **À distance** natif, très fragile ; chaque **4ᵉ projectile = critique garanti** |
| **Berserker** | 140 | 27 | 190 | 7 | 15 % | Gros dégâts + **régén** passive |
| **Rôdeur** | 82 | 16 | 220 | 4 | 18 % | **À distance**, volée de 3 flèches (50 % des dégâts chacune) |
| **Paladin** | 170 | 20 | 172 | 14 | 8 % | Tank + **régén** légère |

Le forgeron (méta-progression) ajoute des bonus permanents, **plafonnés** :

| Amélioration | Par niveau | Niveau max | Bonus max |
|--------------|-----------|-----------|-----------|
| Vitalité | +20 PV | 8 | +160 PV |
| Puissance | +3 dégâts | 8 | +24 |
| Armure | +3 | 6 | +18 |
| Célérité | +12 vitesse | 5 | +60 |

Plafonds globaux : **critique ≤ 75 %** (jamais garanti), **vitesse ≤ 360 px/s**.
Un critique double les dégâts du coup.

## Armes (clic droit / stick droit ; le tir de base dépend de la classe)

| Arme | Cadence | Comportement |
|------|---------|--------------|
| **Attaque de base** | 0,5 s | Orbe simple. Rôdeur = volée de 3 **flèches** (0,35 s, 50 % des dégâts chacune) |
| **Fusil à pompe** | 1,0 s | **4 plombs** en éventail. Meilleur burst au contact, lent, récompense la prise de risque |
| **Laser** | 0,3 s | Trait très rapide (800), précis, longue portée, cadence élevée |
| **Boomerang** | 0,6 s | Ricoche sur les murs (**jusqu'à 4 fois**), touche plusieurs cibles |
| **Perceur** | 0,45 s | Trait rapide (700) qui **traverse** les ennemis alignés |

Overdrive divise la cadence par 2 ; les maîtrises/runes du forgeron modifient cadence et dégâts
par type d'arme.

## Reliques passives

| Relique | Effet | Cumulable |
|---------|-------|-----------|
| **Bottes d'Hermès** | +40 vitesse (borné à 360) | oui |
| **Cœur de Démon** | +40 PV max | oui |
| **Griffe Sanglante** | +8 dégâts | oui |
| **Trèfle Chanceux** | +15 % critique (borné à 75 %) | oui |
| **Écaille de Golem** | +8 armure | oui |
| **Œil Multiple** | +2 projectiles latéraux sur tout tir ; l'éventail s'élargit à chaque exemplaire | **oui** |
| **Amulette Vampirique** | +2 PV par coup porté | non (pas de doublon proposé) |
| **Ankh Régénérant** | +1 PV toutes les 2 s | non |
| **Bourse du Gredin** | +50 % d'or gagné | non |

## Objets actifs (touche R)

| Objet | Effet | Recharge |
|-------|-------|----------|
| **Trousse de soin** | +40 PV | 20 s |
| **Bouclier** | Invincible ~5 s | 15 s |
| **Overdrive** | ×1,5 dégâts, ×1,5 vitesse de déplacement, cadence doublée pendant 4 s | 25 s |
| **Clignotement** | Téléportation (260 px) dans la direction de déplacement + 0,6 s d'invincibilité | 8 s |

## Monstres (PV de base, monde 1, difficulté normale)

| Monstre (type code) | Apparence | PV | Dégâts | Notes |
|---------------------|-----------|----|--------|-------|
| WALKER | gobelin | 55 | 10 | mêlée, lent |
| CHASER | squelette | 45 | 15 | rapide |
| SHOOTER | archer squelette | 38 | 10 | à distance |
| KAMIKAZE | œil volant | 20 | 40 | très rapide, explosif, fragile |
| SLIME | gros champignon | 85 | 10 | se divise en 2 petits à sa mort |
| SMALL_SLIME | petit champignon | 28 | 5 | |
| NECROMANCER | nécromancien | 110 | 15 | invoque des sbires, se téléporte |
| SORCERER | mage de feu | 65 | 15 | boule / zone de feu, nova |

Montée par monde franchi : **PV +42 %**, **dégâts +30 %** (linéaire). Difficulté : facile ×0,75,
difficile ×1,4. **Élite** : PV ×2,2, dégâts ×1,5, vitesse +15 %, butin garanti. Modificateur NG+
« tough » : PV ×1,2. Coop : PV multipliés selon le nombre de joueurs.

## Boss

| Monde | Boss | PV | Dégâts |
|-------|------|----|--------|
| 1 | Le Roi Gobelin | 650 | 15 |
| 2 | Le Roi Liche | 1 050 | 20 |
| 3 | La Reine Démoniaque | 1 800 | 25 |
| 4 | Le Roi Golem | 2 800 | 30 |
| 5 | Aetherax l'Infini | 4 800 | 40 |
| 6 | Le Créateur | 7 200 | 45 |
| 7 | L'Ombre Primordiale | 11 000 | 50 |
| NG+ | Le Reflet | 6 500 (+3 000 par boucle) | — |

Difficulté : facile ×0,7 PV/dégâts, difficile ×1,5 PV / ×1,3 dégâts. NG+ : ×1,4 PV / ×1,25 dégâts
**par cycle complet** (pas par monde). Coop : PV multipliés selon le nombre de joueurs.

**Mécaniques des boss finaux** (Le Créateur, L'Ombre, Le Reflet) :
- **Garde** dès la phase 2 : halo bleu + « GARDE ». Pendant 1,4 s, le boss ne subit que 40 % des
  dégâts (jamais 0). Les ouvertures durent 2,4 s en phase 2, puis 1,7 s en phase 3.
- **Désespoir** sous 15 % de PV : patterns ~2× plus denses, garde coupée.

Le boss est invulnérable pendant sa cinématique d'éveil (~2,6 s).

## Autres

- **Bombes** (F) : explosion de zone (dégâts + auto-dégât), casse les murs fêlés → salles secrètes.
- **Objets consommables** : clés (portes verrouillées), bombes.
- Où les obtenir : **marchand** (or de run) pour armes/objets ; **coffres** et récompenses de salle.
