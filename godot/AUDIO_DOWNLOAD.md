# Musiques (mintodog / OpenGameArt) — INSTALLÉES ✅

Les pistes sont en place dans `assets/sounds/` (renommées en noms « propres » sans espaces
pour un packaging fiable) et **vérifiées** (chargement + boucle OK). Mapping final :

| Fichier | Contexte | Piste d'origine (mintodog) |
|---|---|---|
| `boss_w0.ogg` | Boss Monde 1 (Roi Gobelin) | Hard Battle 2 |
| `boss_w1.ogg` | Boss Monde 2 (Roi Liche) | Trance Boss Battle |
| `boss_w2.ogg` | Boss Monde 3 (Reine Démoniaque) | Heavy Battle 1 |
| `boss_w3.ogg` | Boss Monde 4 (Roi Golem) | Hard Dungeon |
| `boss_w4.ogg` | Boss Monde 5 (Aetherax) | Heavy Dungeon |
| `boss_w5.ogg` | Boss Monde 6 (Le Créateur) | Heavy Boss Battle 1 |
| `boss_w6.ogg` | Boss Monde 7 (L'Ombre Primordiale, final) | Heavy Boss Battle 2 |
| `music_world.ogg` | Exploration (salles normales) | Trance Dungeon |
| `music_menu.ogg` | Menu + hub | Magic Puzzle Title |
| `victory_music.ogg` | Victoire (jingle, 1×) | Cozy Puzzle Clear (Jingle) |
| `gameover_music.ogg` | Défaite (jingle, 1×) | Cozy Puzzle Failure (Jingle) |

L'**égaliseur** (bus Music, basses+/aigus−) et le **slider Musique** des Réglages s'appliquent
à toutes ces pistes.

> ⚠️ **Crédits** : ajoute « Musique : mintodog (OpenGameArt.org) » dans `assets/CREDITS.txt`
> (et respecte la licence indiquée sur chaque page — CC0 ou CC-BY selon les pistes).
> Pour changer une association, édite `BOSS_MUSIC` dans `autoload/GameData.gd` ou les chemins
> `music_world/menu/victory/gameover` dans les scripts (`World`, `CoopWorld`, `Main`).
