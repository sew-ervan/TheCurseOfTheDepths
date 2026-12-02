# Archive — anciens portraits Boss 0/1 + 6 classes (remplacés 2026-12)

Ces fichiers sont les **anciens** portraits, conservés HORS du build commercial pour traçabilité.
Ils ont été **remplacés par des créations originales** (`godot/tools/gen_char_portraits.gd`) car leur
provenance était documentée comme « IA locale » non vérifiée — insuffisant pour une licence
commerciale claire.

## Contenu
- `bosses/boss_roi_gobelin.png`, `bosses/boss_roi_liche.png` — portraits de dialogue des boss 0 et 1
  (distincts des sprites de COMBAT Elthen `textures/Boss_1_*`/`Boss_2_*`, qui sont conservés).
- `classes/portrait_{knight,assassin,mage,berserker,ranger,paladin}.png` — portraits de classe
  (écran de sélection / statues du hub).

## Remplacement
- Outil : `godot/tools/gen_char_portraits.gd` (100 % procédural, API Image de Godot 4.7).
- Date : 2026-12-02.
- Méthode : silhouette par metaballs distincte + ombrage directionnel + liseré + VFX d'identité,
  fond transparent. Chaque sujet garde son identité (Gobelin : oreilles/couronne/crocs ; Liche :
  crâne/orbites cyan/couronne d'os ; classes : coiffe propre par classe). Voir
  `godot/legal/ASSET_PROVENANCE.md`.
- Ne pas réintégrer ces fichiers dans le build vendu.
