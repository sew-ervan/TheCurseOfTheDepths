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
| 5.5 NEXT mobile : mémoire et fluidité | ⬜ | |
| 5.6 Reprendre la partie (solo) | 🟡 | `test_resume` |
| 6. Compatibilité globale | 🔨 | tests relancés à chaque lot |
| 8. NEXT, transformation artistique | ⬜ | étapes ci-dessous |

### Mesures des profils (PC, carte graphique puissante, 1280×720, `tools/bench_gfx.gd`)

| Monde 1 | Faible | Moyen | Élevé | Ultra |
|---|---|---|---|---|
| NEXT, temps GPU | 0,17 ms | 0,43 ms | 1,08 ms | 2,41 ms |
| NEXT, triangles | 114 k | 879 k | 2,45 M | 11,9 M |
| NEXT, mémoire vidéo | 81 Mo | 150 Mo | 293 Mo | 543 Mo |
| OG (monde 7), temps GPU | 0,07 ms | 0,09 ms | 0,27 ms | 0,28 ms |
| OG (monde 7), mémoire vidéo | 68 Mo | 74 Mo | 134 Mo | 134 Mo |

En OG, Ultra ne se distingue d'Élevé que par les particules, les ombres adoucies, plus de tirs lumineux et les ennemis
d'élite qui éclairent le sol : au repos, les mesures sont presque égales.

## NEXT : transformation artistique (lot 8)

| Étape | État |
|---|---|
| 1. Audit visuel complet (captures de chaque modèle et monde) | ⬜ |
| 2. Direction artistique | ⬜ |
| 3. Personnages et ennemis | ⬜ |
| 4. Sept boss et boss final | ⬜ |
| 5. Environnements, une identité par monde | ⬜ |
| 6. Éclairages et effets | ⬜ |
| 7. Animations et sensations | ⬜ |
| 8. Interface NEXT | ⬜ |
| 9. Optimisation et cohérence | ⬜ |

### Défauts visibles
À remplir par l'audit (étape 1).

### Fiches
Aucune pour l'instant.
