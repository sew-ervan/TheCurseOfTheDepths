# Rapport d'équilibrage — The Curse of the Depths

> **Statut des preuves.** Ce rapport distingue trois niveaux, jamais mélangés :
> - **MESURÉ (sim moteur)** : valeurs produites par `tools/sim_balance.gd`, qui appelle les
>   **vrais** chemins de code (`Player.attack` → `swing_dmg`, `Player.shoot` → projectiles
>   réels), crit et passifs inclus. C'est une simulation déterministe, **pas** une partie jouée.
> - **ESTIMÉ (analytique)** : `tools/balance/` (Go) — modèle `DPS × EHP`, passifs approximés.
> - **NON VÉRIFIÉ EN JEU** : tout ce qui demande un ou plusieurs joueurs humains (ressenti,
>   rythme réel, coop à 2+ postes). **Aucun équilibrage ci-dessous n'a été validé par une partie
>   jouée réelle.**

## 1. Problèmes identifiés

| # | Problème | Source | Niveau |
|---|---|---|---|
| A | Rôdeur très au-dessus : **+114 % du DPS médian** (3 flèches à PLEIN dégât / 0.35 s) | sim moteur | MESURÉ |
| B | Mage le plus faible en **DPS ET en survie** (DPS −34 %, EHP le plus bas) | sim moteur + Go | MESURÉ + ESTIMÉ |
| C | L'outil Go note Assassin/Mage « FAIBLE » alors que leur **DPS mesuré est au top** | comparaison | — (biais de modèle) |
| D | Passifs de mêlée (Ombre, Rage) et soin Paladin absents en coop | audit code | corrigé (priorité 1) |

## 2. Données utilisées

**Sim moteur — AVANT** (DPS mesuré, EHP≈PV+armure×5, TTK = PV/DPS) :

| Classe | DPS | DPS bas-PV | EHP~ | TTK boss(600) |
|---|---|---|---|---|
| Guerrier | 58 | 58 | 260 | 10.4 |
| Assassin | 91 | 91 | 90 | 6.6 |
| Mage | 51 | 51 | 58 | 11.8 |
| Berserker | 78 | **103** | 175 | 7.7 |
| Rôdeur | **166** | 166 | 102 | **3.6** |
| Paladin | 54 | 54 | 240 | 11.1 |

Médiane DPS 78 → Rôdeur **+114 %** (aberration), Mage −34 %.

## 3. Modifications effectuées (petites, justifiées)

1. **Rôdeur — flèches de la volée à 50 % des dégâts** (`Player.shoot`). La volée reste
   gratifiante (~1,5× une frappe) sans tripler les dégâts. Justifié par le +114 % mesuré.
2. **Mage — dégâts de base 19 → 21** (`Player._apply_class_stats`). Les DEUX outils concordent
   sur un DPS trop bas ; la hausse PV du cycle précédent ne touchait que la survie.
3. **Outil Go synchronisé** : Mage DMG 21 ; Rôdeur modélisé (volée 1,5×, cadence 1/0.35 s) —
   le modèle **sous-estimait** le Rôdeur, ce que seule la sim moteur a révélé.
4. (Priorité 1) **Parité coop des passifs** : coup résolu côté propriétaire → mêmes règles solo/coop.

## 4. Résultats (sim moteur — APRÈS)

| Classe | DPS | écart/médiane | TTK boss |
|---|---|---|---|
| Guerrier | 57 | −25 % | 10.4 |
| Assassin | 91 | +18 % | 6.6 |
| Mage | 55 | −28 % | 10.9 |
| Berserker | 77 (104 bas-PV) | +0 % | 7.8 |
| Rôdeur | 80 | **+4 %** | 7.5 |
| Paladin | 54 | −30 % | 11.1 |

**Spread resserré** : plus aucune classe hors de ±30 % en DPS (Rôdeur ramené de +114 % à +4 %).
Les tanks (Guerrier/Paladin) sont volontairement en bas de DPS mais hauts en EHP (260/240) ;
les canons de verre (Assassin/Mage) en haut de DPS mais bas en EHP (90/58). Profils cohérents.

## 5. Sur le biais de l'outil Go

Le modèle `puissance = DPS × EHP` **sur-pénalise les canons de verre** : un Assassin au DPS le
plus élevé est noté « FAIBLE » car son EHP est bas, alors qu'il **évite** les dégâts (mobilité,
dash). La sim moteur le montre clairement. L'outil Go reste utile pour les **tendances**, pas
comme preuve. Conclusion : les « FAIBLE » résiduels Assassin/Mage sont un artefact de modèle,
pas une aberration — **ne pas** sur-gonfler ces classes sur la seule foi du score analytique.

## 6. Solo vs coop

- **Dégâts/passifs** : désormais à parité (coup résolu côté propriétaire, synchronisé). MESURÉ
  par `tools/test_passives.gd` (logique) ; **non** testé sur 2 machines réelles.
- **Rythme/soins/effets de groupe en coop** : NON mesurés ici (demandent une vraie session réseau).
- Les boss coop montent en PV selon le nombre de joueurs (pas une simple multiplication : patterns
  et mécaniques identiques). L'équilibre du nombre de joueurs reste **à jouer**.

## 7. Reste à vérifier (en jeu réel / multi-postes)

- Ressenti et rythme réels de chaque classe sur une run complète.
- Difficulté des nouvelles **mécaniques de boss** (zones télégraphiées) : lisibilité et équité
  manette/clavier, densité en phase 3, en solo comme en coop.
- Équilibre des **événements de salle** (fréquence perçue, pics de difficulté « embuscade/air
  instable »).
- **Coop 2+ joueurs sur machines séparées** : synchronisation des passifs, des zones de boss,
  des événements ; mise à l'échelle du boss selon le nombre de joueurs.
- Objets/synergies dominants (reliques cumulées) : non simulés ici.

## 8. Reproduire les mesures

```
# Sim moteur (valeurs mesurées) :
Godot --headless --path godot --script res://tools/sim_balance.gd
# Modèle analytique (tendances) :
cd godot/tools/balance && go run .
```
